clear all; clc;
more off;

% Desactivar advertencias en Octave y cargar paquetes necesarios
if (exist('OCTAVE_VERSION', 'builtin') ~= 0)
    warning('off', 'all');
    try pkg load statistics; catch; end
end

fprintf('===============================================================\n');
fprintf('   SISTEMA DE TESTEO MASIVO MULTIMODELO (BAGGING PONDERADO)\n');
fprintf('===============================================================\n\n');

% 1. LECTURA ADAPTADA DE LOS EXCELES / CSVS DE TESTEO
function data = leer_csv_test(nombre_archivo)
    if ~exist(nombre_archivo, 'file')
        error('El archivo %s no existe en la ruta.', nombre_archivo);
    end
    contenido = fileread(nombre_archivo);
    lineas = strsplit(contenido, {'\n', '\r'});
    data = [];

    % Empezamos en 2 para saltar la cabecera (SepsisLabel, Age, Gender...)
    for i = 2:length(lineas)
        t = strtrim(lineas{i});
        if ~isempty(t)
            fila_celdas = regexp(t, ',', 'split');
            if length(fila_celdas) >= 54 % Validar dimensiones mínimas del vector médico
                fila_num = zeros(1, length(fila_celdas));
                for j = 1:length(fila_celdas)
                    val_str = strtrim(fila_celdas{j});
                    if isempty(val_str) || strcmpi(val_str, 'NaN')
                        fila_num(j) = 0; % Cero por defecto para datos faltantes en test
                    else
                        fila_num(j) = str2double(val_str);
                    end
                end
                data = [data; fila_num];
            end
        end
    end
end

try
    fprintf('Cargando bases de datos de testeo...\n');
    test_sirs   = leer_csv_test('SIRS_test_FINAL.csv');
    test_sepsis = leer_csv_test('Sepsis_test_FINAL.csv');
catch ME
    fprintf('ERROR CRÍTICO AL LEER LOS ARCHIVOS: %s\n', ME.message); return;
end

% Columna 1 = SepsisLabel (1 para SIRS, 2 para Sepsis según el motor original)
X_test_raw = [test_sirs(:, 2:end); test_sepsis(:, 2:end)];
y_real     = [ones(size(test_sirs, 1), 1); 2 * ones(size(test_sepsis, 1), 1)];

n_pacientes = size(X_test_raw, 1);
preds_ensemble = zeros(n_pacientes, 1);
scores_sepsis = zeros(n_pacientes, 1); % Confianza/votos hacia Sepsis (esencial para AUC)

fprintf('¡Datos cargados con éxito! Evaluando %d pacientes en total.\n\n', n_pacientes);

% 2. VERIFICACIÓN DE MODELOS PREENTRENADOS (REQUISITOS DEL DOCUMENTO)
red_disp = exist('red_uwu.mat', 'file') == 2;
knn_disp = exist('modelo_knn_campeon.mat', 'file') == 2;
bayes_disp = exist('modelo_bayesiano.mat', 'file') == 2;
svm_disp = exist('modelo_sepsis_binario.mat', 'file') == 2 && exist('svmpredict', 'file') == 3;

if red_disp; mod_red = load('red_uwu.mat'); end
if knn_disp; mod_knn = load('modelo_knn_campeon.mat'); end
if bayes_disp; mod_bay = load('modelo_bayesiano.mat'); end
if svm_disp; mod_svm = load('modelo_sepsis_binario.mat'); end

% 3. EJECUCIÓN DEL MOTOR MULTIMODELO FILA POR FILA (REPLICANDO LA APP)
fprintf('Procesando inferencia clínica con ponderación de votos (Bagging)...\n');

for i = 1:n_pacientes
    X_paciente = X_test_raw(i, :);

    votos_sepsis = 0;
    votos_sirs = 0;

    % --- 1. MODELO: RED NEURONAL ---
    if red_disp
        red = mod_red.red;
        if size(red.b1, 2) > 1; red.b1 = red.b1'; end
        if size(red.b2, 2) > 1; red.b2 = red.b2'; end
        rango = red.valMax - red.valMin; rango(rango == 0) = 1;
        X_norm = ((red.ymax - red.ymin) * (X_paciente - red.valMin)) ./ rango + red.ymin;
        X_norm(isnan(X_norm)) = red.ymin;

        s_max = @(z) exp(z - max(z, [], 1)) / sum(exp(z - max(z, [], 1)), 1);
        a1 = tanh(red.W1 * X_norm' + red.b1);
        a2 = s_max(red.W2 * a1 + red.b2);

        if (a2(1) * 100) >= 50
            votos_sepsis = votos_sepsis + 0.2744; % Peso del documento
        else
            votos_sirs = votos_sirs + 0.2744;
        end
    end

    % --- 2. MODELO: KNN CAMPEÓN ---
    if knn_disp
        X_norm_knn = (X_paciente - mod_knn.mu) ./ mod_knn.sigma;
        X_norm_knn(isnan(X_norm_knn)) = 0;

        distancias = sum(abs(mod_knn.X_train_norm - X_norm_knn), 2);
        [dists, idx] = sort(distancias);
        dists_k = dists(1:31);
        idx_k = idx(1:31);

        pesos = 1 ./ (dists_k + 1e-5);
        etiquetas_vecinos = mod_knn.y_train(idx_k);
        fuerza_total = sum(pesos);
        fuerza_sepsis = sum(pesos(etiquetas_vecinos == 2));

        if ((fuerza_sepsis / fuerza_total) * 100) >= 39
            votos_sepsis = votos_sepsis + 0.2530; % Peso del documento
        else
            votos_sirs = votos_sirs + 0.2530;
        end
    end

    % --- 3. MODELO: MOTOR BAYESIANO (KDE) ---
    if bayes_disp
        X_pac_bayes = X_paciente(:, mod_bay.columnas_clave);
        for j_b = 1:size(X_pac_bayes, 2)
            if isnan(X_pac_bayes(j_b)) || X_pac_bayes(j_b) == 0
                X_pac_bayes(j_b) = mod_bay.med_global(j_b);
            end
        end
        X_pac_bayes(:, mod_bay.cols_to_log) = log(max(X_pac_bayes(:, mod_bay.cols_to_log), 0) + 1);
        X_pac_norm_bayes = max(min((X_pac_bayes - mod_bay.med_global) ./ mod_bay.mad_global, 3), -3);

        log_ps = 0; log_pi = 0;
        for j_b = 1:size(mod_bay.X_sep_norm, 2)
            u = (mod_bay.X_sep_norm(:, j_b) - X_pac_norm_bayes(j_b)) / mod_bay.h_sep(j_b);
            cat = exp(-0.5 * u.^2) ./ (sqrt(2 * pi) * mod_bay.h_sep(j_b));
            log_ps = log_ps + log(mean(cat) + 1e-8);
        end
        log_ps = log_ps + log(mod_bay.p_sep);

        for j_b = 1:size(mod_bay.X_sirs_norm, 2)
            u = (mod_bay.X_sirs_norm(:, j_b) - X_pac_norm_bayes(j_b)) / mod_bay.h_sirs(j_b);
            cat = exp(-0.5 * u.^2) ./ (sqrt(2 * pi) * mod_bay.h_sirs(j_b));
            log_pi = log_pi + log(mean(cat) + 1e-8);
        end
        log_pi = log_pi + log(mod_bay.p_sirs);

        max_log = max(log_ps, log_pi);
        prob_sepsis_b = exp(log_ps - max_log) / (exp(log_ps - max_log) + exp(log_pi - max_log));

        if prob_sepsis_b >= mod_bay.umbral_optimo
            votos_sepsis = votos_sepsis + 0.2133; % Peso del documento
        else
            votos_sirs = votos_sirs + 0.2133;
        end
    end

    % --- 4. MODELO: MÁQUINA DE SOPORTE VECTORIAL (SVM) ---
    if svm_disp
        X_norm_svm = (X_paciente - mod_svm.mu) ./ mod_svm.sigma;
        X_norm_svm(isnan(X_norm_svm)) = 0;
        [preds_calc, ~, ~] = svmpredict([0;0], [X_norm_svm; X_norm_svm], mod_svm.modelo_svm, '-q');

        if preds_calc(1) == 1
            votos_sepsis = votos_sepsis + 0.2590; % Peso del documento
        else
            votos_sirs = votos_sirs + 0.2590;
        end
    end

    % Guardar la magnitud de votos acumulados para Sepsis como score continuo
    scores_sepsis(i) = votos_sepsis;

    % RESOLUCIÓN DEL BAGGING CON EVALUACIÓN CLÍNICA
    if votos_sepsis > votos_sirs
        preds_ensemble(i) = 2; % Sepsis
    elseif votos_sepsis == votos_sirs
        preds_ensemble(i) = 2; % Precaución/Equilibrio asignado a Sepsis en el documento original
    else
        preds_ensemble(i) = 1; % SIRS
    end
end

% 4. AUDITORÍA FINAL DE EFICACIA CLÍNICA Y MÉTRICAS ACTUALES
total_reales_sirs = sum(y_real == 1);
sirs_correcto     = sum(preds_ensemble(y_real == 1) == 1); % TN
sirs_incorrecto   = sum(preds_ensemble(y_real == 1) == 2); % FP

total_reales_seps = sum(y_real == 2);
seps_correcto     = sum(preds_ensemble(y_real == 2) == 2); % TP
seps_incorrecto   = sum(preds_ensemble(y_real == 2) == 1); % FN

accuracy          = (sum(preds_ensemble == y_real) / length(y_real)) * 100;
precision_clinica = seps_correcto / (seps_correcto + sirs_incorrecto); % PPV
sensibilidad      = seps_correcto / total_reales_seps;                 % Recall / Sensibilidad
especificidad     = (sirs_correcto / total_reales_sirs) * 100;

if (precision_clinica + sensibilidad) > 0
    f1_score = 2 * (precision_clinica * sensibilidad) / (precision_clinica + sensibilidad);
else
    f1_score = 0;
end

% Calcular AUC actual mediante el método robusto de Wilcoxon-Mann-Whitney
% Mapeo temporal lógico a binario estricto: SIRS = 0, Sepsis = 1
y_true_bin = zeros(length(y_real), 1);
y_true_bin(y_real == 2) = 1;

pos_scores_orig = scores_sepsis(y_true_bin == 1);
neg_scores_orig = scores_sepsis(y_true_bin == 0);
num_pares_orig  = sum(sum(pos_scores_orig > neg_scores_orig')) + 0.5 * sum(sum(pos_scores_orig == neg_scores_orig'));
auc_area        = num_pares_orig / (length(pos_scores_orig) * length(neg_scores_orig));

% Cadenas de texto para visualización de modelos activos
txt_red = 'NO'; if red_disp; txt_red = 'SÍ'; end
txt_knn = 'NO'; if knn_disp; txt_knn = 'SÍ'; end
txt_bay = 'NO'; if bayes_disp; txt_bay = 'SÍ'; end
txt_svm = 'NO'; if svm_disp; txt_svm = 'SÍ'; end

% Despliegue de Resultados Clínicos Originales
fprintf('===============================================================\n');
fprintf('     REPORTE DE AUDITORÍA HISTÓRICA DEL ENSAMBLE PONDERADO\n');
fprintf('===============================================================\n');
fprintf(' Modelos Activos en Test: \n');
fprintf('   - Red Neuronal: %s | - KNN Campeón: %s\n', txt_red, txt_knn);
fprintf('   - M. Bayesiano: %s | - SVM Integrado: %s\n', txt_bay, txt_svm);
fprintf('---------------------------------------------------------------\n');
fprintf(' ACCURACY GLOBAL DEL ENSEMBLE:   %.2f%%\n', accuracy);
fprintf(' F1-SCORE (Control SEPSIS):      %.4f (%.2f%%)\n', f1_score, f1_score * 100);
fprintf(' AUC (ÁREA BAJO LA CURVA ROC):   %.4f\n', auc_area);
fprintf('---------------------------------------------------------------\n\n');

fprintf('                    PREDICCIÓN DETECTADA\n');
fprintf('                      SIRS (Clase 1)     SEPSIS (Clase 2)\n');
fprintf('                  +------------------+------------------+\n');
fprintf(' REAL: SIRS       |       %4d       |       %4d       |\n', sirs_correcto, sirs_incorrecto);
fprintf('                  +------------------+------------------+\n');
fprintf(' REAL: SEPSIS     |       %4d       |       %4d       |\n', seps_incorrecto, seps_correcto);
fprintf('                  +------------------+------------------+\n\n');

fprintf('---------------------------------------------------------------\n');
fprintf('MÉTRICAS CLÍNICAS DE CONTROL:\n');
fprintf('  - Especificidad (Control SIRS):   %.2f%% (%d/%d)\n', especificidad, sirs_correcto, total_reales_sirs);
fprintf('  - Sensibilidad (Recall Sepsis):   %.2f%% (%d/%d)\n', sensibilidad * 100, seps_correcto, total_reales_seps);
fprintf('===============================================================\n');

% =========================================================================
%   NUEVO: CÓDIGO DE BOOTSTRAPPING PARA EL ENSAMBLE CONSOLIDADO
%   (1000 ITERACIONES - 95% INTERVALO DE CONFIANZA)
% =========================================================================
% Homologamos vectores a binario puro (0 y 1) para el muestreo exacto
y_pred_bin = zeros(n_pacientes, 1);
y_pred_bin(preds_ensemble == 2) = 1;

B = 1000;
boot_acc = zeros(B, 1);
boot_f1  = zeros(B, 1);
boot_auc = zeros(B, 1);

fprintf('\nCalculando Bootstrap para el Ensamble Ponderado (1000 iteraciones)... Por favor espera.\n');

for b = 1:B
    % Muestreo aleatorio con reemplazo indexado al set de prueba del ensamble
    idx = randi(n_pacientes, n_pacientes, 1);

    sample_true   = y_true_bin(idx);
    sample_pred   = y_pred_bin(idx);
    sample_scores = scores_sepsis(idx);

    % Calcular la matriz de confusión para la muestra aleatoria b
    tp_b = sum((sample_true == 1) & (sample_pred == 1));
    tn_b = sum((sample_true == 0) & (sample_pred == 0));
    fp_b = sum((sample_true == 0) & (sample_pred == 1));
    fn_b = sum((sample_true == 1) & (sample_pred == 0));

    % Accuracy de la iteración b
    boot_acc(b) = (tp_b + tn_b) / n_pacientes;

    % F1-Score de la iteración b
    if (tp_b + fp_b) > 0, pres_b = tp_b / (tp_b + fp_b); else, pres_b = 0; end
    if (tp_b + fn_b) > 0, rec_b  = tp_b / (tp_b + fn_b); else, rec_b = 0; end

    if (pres_b + rec_b) > 0
        boot_f1(b) = 2 * (pres_b * rec_b) / (pres_b + rec_b);
    else
        boot_f1(b) = 0;
    end

    % AUC mediante rangos de Wilcoxon-Mann-Whitney para los scores del ensamble en la muestra b
    pos_scores_b = sample_scores(sample_true == 1);
    neg_scores_b = sample_scores(sample_true == 0);
    n_pos = length(pos_scores_b);
    n_neg = length(neg_scores_b);

    if n_pos > 0 && n_neg > 0
        num_pares_b = sum(sum(pos_scores_b > neg_scores_b')) + 0.5 * sum(sum(pos_scores_b == neg_scores_b'));
        boot_auc(b) = num_pares_b / (n_pos * n_neg);
    else
        boot_auc(b) = 0.5;
    end
end

% 5. Extracción de los percentiles del Intervalo de Confianza del 95% (2.5% y 97.5%)
boot_acc_sorted = sort(boot_acc);
boot_f1_sorted  = sort(boot_f1);
boot_auc_sorted = sort(boot_auc);

idx_low  = max(1, round(B * 0.025));   % Posición 25
idx_high = min(B, round(B * 0.975));   % Posición 975

ci_acc = [boot_acc_sorted(idx_low), boot_acc_sorted(idx_high)] * 100;
ci_f1  = [boot_f1_sorted(idx_low), boot_f1_sorted(idx_high)] * 100;
ci_auc = [boot_auc_sorted(idx_low), boot_auc_sorted(idx_high)];

% 6. Despliegue Consolidado para la Tabla 5 de tu artículo académico
fprintf('\n=======================================================\n');
fprintf('   RESULTADOS FINALES DEL ENSAMBLE PARA LA TABLA 5 (95%% CI)\n');
fprintf('=======================================================\n');
fprintf('Ensamble Accuracy actual: %.2f%%\n', accuracy);
fprintf('Ensamble Accuracy 95%% CI: [%.2f%%, %.2f%%]\n', ci_acc(1), ci_acc(2));
fprintf('-------------------------------------------------------\n');
fprintf('Ensamble F1-Score actual: %.4f (%.2f%%)\n', f1_score, f1_score * 100);
fprintf('Ensamble F1-Score 95%% CI: [%.4f, %.4f]\n', ci_f1(1)/100, ci_f1(2)/100);
fprintf('-------------------------------------------------------\n');
fprintf('Ensamble AUC actual:      %.4f\n', auc_area);
fprintf('Ensamble AUC 95%% CI:      [%.3f, %.3f]\n', ci_auc(1), ci_auc(2));
fprintf('=======================================================\n\n');
