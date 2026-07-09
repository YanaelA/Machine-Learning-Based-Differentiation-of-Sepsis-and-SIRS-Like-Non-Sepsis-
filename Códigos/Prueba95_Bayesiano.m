clc; clear all; close all;

fprintf('    EVALUACIÓN DE LA BASE DE DATOS     \n');
%Archivos de testeo
archivo_sepsis = 'Sepsis_test_FINAL.csv';
archivo_sirs   = 'SIRS_test_FINAL.csv';


% Numero de columnas
function c = mi_columns(x), if exist('columns', 'builtin') == 5, c = columns(x); else c = size(x, 2); end; end
%Funcion densidad KDE
function log_p = calc_log_kde(x_test, X_train, h)
    log_p = 0;
    for j = 1:mi_columns(X_train)
        u = (X_train(:, j) - x_test(j)) / h(j);
        ker = exp(-0.5 * u.^2) ./ (sqrt(2 * pi) * h(j));
        p_feat = mean(ker);
        log_p = log_p + log(p_feat + 1e-8);
    end
end

% Carga de modelo preentrenado
if exist('modelo_bayesiano.mat', 'file') ~= 2
    error('ERROR: No se encuentra "modelo_bayesiano.mat". Asegúrate de que esté en la ruta actual.');
end
load('modelo_bayesiano.mat', 'med_global', 'mad_global', 'X_sep_norm', 'X_sirs_norm', ...
                             'h_sep', 'h_sirs', 'p_sep', 'p_sirs', ...
                             'columnas_clave', 'cols_to_log', 'umbral_optimo');
% Carga de archivos para testear
datos_combinados = [];

if exist(archivo_sepsis, 'file') == 2
    fprintf('Cargando datos de Sepsis: %s...\n', archivo_sepsis);
    datos_sep = dlmread(archivo_sepsis, ',', 1, 0);
    datos_combinados = [datos_combinados; datos_sep];
else
    warning('No se encontró el archivo de Sepsis: %s', archivo_sepsis);
end

if exist(archivo_sirs, 'file') == 2
    fprintf('Cargando datos de SIRS: %s...\n', archivo_sirs);
    datos_sirs = dlmread(archivo_sirs, ',', 1, 0);
    datos_combinados = [datos_combinados; datos_sirs];
else
    warning('No se encontró el archivo de SIRS: %s', archivo_sirs);
end

if isempty(datos_combinados)
    error('ERROR: No se pudo cargar ningún archivo de prueba.');
end

% Separación de etiquetas y características
y_real = datos_combinados(:, 1);          % Columna 1: SepsisLabel
X_test_full = datos_combinados(:, 2:end);  % Resto de columnas: Características

num_pacientes = size(X_test_full, 1);
y_pred = zeros(num_pacientes, 1);
scores_bayes = zeros(num_pacientes, 1);    % NUEVO: Guardar probabilidades para AUC

% Clasificador Bayesiano
fprintf('Clasificando %d pacientes en lote de prueba...\n', num_pacientes);

for i = 1:num_pacientes
    X_paciente_full = X_test_full(i, :);
    X_paciente_clave = X_paciente_full(:, columnas_clave);

    % Imputación con Mediana Global para valores faltantes o ceros incorrec.
    for j = 1:mi_columns(X_paciente_clave)
        if isnan(X_paciente_clave(j)) || X_paciente_clave(j) == 0
            X_paciente_clave(j) = med_global(j);
        end
    end

    % Transformación y Normalización
    X_paciente_clave(:, cols_to_log) = log(max(X_paciente_clave(:, cols_to_log), 0) + 1);
    X_paciente_norm = max(min((X_paciente_clave - med_global) ./ mad_global, 3), -3);

    % Cálculo Bayesiano KDE
    log_ps = calc_log_kde(X_paciente_norm, X_sep_norm, h_sep) + log(p_sep);
    log_pi = calc_log_kde(X_paciente_norm, X_sirs_norm, h_sirs) + log(p_sirs);

    max_log = max(log_ps, log_pi);
    prob_sepsis = exp(log_ps - max_log) / (exp(log_ps - max_log) + exp(log_pi - max_log));

    scores_bayes(i) = prob_sepsis; % NUEVO: Guardamos la probabilidad calculada

    % Clasificación final según el umbral óptimo
    if prob_sepsis >= umbral_optimo
        y_pred(i) = 1; % Predice Sepsis
    else
        y_pred(i) = 0; % Predice SIRS
    end
end


% Matriz de confusión puntual
TP = sum((y_real == 1) & (y_pred == 1));
TN = sum((y_real == 0) & (y_pred == 0));
FP = sum((y_real == 0) & (y_pred == 1));
FN = sum((y_real == 1) & (y_pred == 0));

% Metricas de evaluacion puntuales
exactitud     = (TP + TN) / num_pacientes * 100;
precision     = TP / (TP + FP) * 100;
recall        = TP / (TP + FN) * 100;
especificidad = TN / (TN + FP) * 100;

if (precision + recall) > 0
    f1_score = 2 * (precision * recall) / (precision + recall);
else
    f1_score = 0;
end

% Calcular AUC original mediante método probabilístico robusto
pos_scores = scores_bayes(y_real == 1);
neg_scores = scores_bayes(y_real == 0);
num_pares_correctos = sum(sum(pos_scores > neg_scores')) + 0.5 * sum(sum(pos_scores == neg_scores'));
auc_val = num_pares_correctos / (length(pos_scores) * length(neg_scores));

% =========================================================================
%   CÓDIGO DE BOOTSTRAPPING PARA BAYES (1000 ITERACIONES - 95% CI)
% =========================================================================
% Homologamos nombres de variables para el remuestreo
y_true_bin = y_real;
y_pred_bin = y_pred;
score_bin  = scores_bayes;

B = 1000;
boot_acc = zeros(B, 1);
boot_f1  = zeros(B, 1);
boot_auc = zeros(B, 1);

fprintf('\nCalculando Bootstrap para el Modelo Bayesiano (1000 iteraciones)... Por favor espera.\n');

for b = 1:B
    % Muestreo aleatorio con reemplazo indexado al tamaño del set de prueba
    idx = randi(num_pacientes, num_pacientes, 1);

    sample_true   = y_true_bin(idx);
    sample_pred   = y_pred_bin(idx);
    sample_scores = score_bin(idx);

    % Calcular la matriz de confusión para la muestra aleatoria b
    tp_b = sum((sample_true == 1) & (sample_pred == 1));
    tn_b = sum((sample_true == 0) & (sample_pred == 0));
    fp_b = sum((sample_true == 0) & (sample_pred == 1));
    fn_b = sum((sample_true == 1) & (sample_pred == 0));

    % Métrica de exactitud (guardada de 0 a 1 para normalizar el CI final)
    boot_acc(b) = (tp_b + tn_b) / num_pacientes;

    % Métrica F1-Score
    if (tp_b + fp_b) > 0, pres_b = tp_b / (tp_b + fp_b); else, pres_b = 0; end
    if (tp_b + fn_b) > 0, rec_b  = tp_b / (tp_b + fn_b); else, rec_b = 0; end

    if (pres_b + rec_b) > 0
        boot_f1(b) = 2 * (pres_b * rec_b) / (pres_b + rec_b);
    else
        boot_f1(b) = 0;
    end

    % Métrica AUC por rangos de Wilcoxon-Mann-Whitney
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

% Extracción de los percentiles del Intervalo de Confianza del 95% (2.5% y 97.5%)
boot_acc_sorted = sort(boot_acc);
boot_f1_sorted  = sort(boot_f1);
boot_auc_sorted = sort(boot_auc);

idx_low  = max(1, round(B * 0.025));   % Posición 25
idx_high = min(B, round(B * 0.975));   % Posición 975

ci_acc = [boot_acc_sorted(idx_low), boot_acc_sorted(idx_high)] * 100;
ci_f1  = [boot_f1_sorted(idx_low), boot_f1_sorted(idx_high)] * 100;
ci_auc = [boot_auc_sorted(idx_low), boot_auc_sorted(idx_high)];

% =========================================================================
% DESPLIEGUE CONSOLIDADO DE MÉTRICAS (MÉTRICA ACTUAL + 95% CI)
% =========================================================================
fprintf('\n========================================================\n');
fprintf('             METRICAS DE EVALUACION FINAL (BAYES)       \n');
fprintf('========================================================\n');
fprintf('Exactitud (Accuracy):  %.2f%%\n', exactitud);
fprintf('Exactitud 95%% CI:      [%.2f%%, %.2f%%]\n', ci_acc(1), ci_acc(2));
fprintf('--------------------------------------------------------\n');
fprintf('Precisión:              %.2f%%\n', precision);
fprintf('Sensibilidad (Recall): %.2f%%\n', recall);
fprintf('Especificidad:          %.2f%%\n', especificidad);
fprintf('--------------------------------------------------------\n');
fprintf('F1-Score actual:        %.4f\n', f1_score / 100);
fprintf('F1-Score 95%% CI:        [%.4f, %.4f]\n', ci_f1(1)/100, ci_f1(2)/100);
fprintf('--------------------------------------------------------\n');
fprintf('AUC actual:             %.4f\n', auc_val);
fprintf('AUC 95%% CI:             [%.3f, %.3f]\n', ci_auc(1), ci_auc(2));
fprintf('========================================================\n\n');
