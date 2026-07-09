clear all; clc;
more off;

% =========================================================================
% 1. CONFIGURACIÓN DE RUTA Y ENTORNO
% =========================================================================
mi_ruta = 'C:\Users\alan0\Desktop\Congreso';
if ~exist(mi_ruta, 'dir')
    fprintf('ERROR CRÍTICO: La ruta especificada no existe: %s\n', mi_ruta);
    return;
end
cd(mi_ruta);
fprintf('===============================================================\n');
fprintf(' SISTEMA INTELIGENTE DE DIAGNÓSTICO BINARIO (SIRS vs SEPSIS)\n');
fprintf('===============================================================\n\n');

% =========================================================================
% 2. MOTOR KNN OPTIMIZADO (Modificado para extraer Scores de probabilidad)
% =========================================================================
function [preds, scores] = mi_knn_nucleo_campeon(test_norm, train_norm, labels, k, umbral)
    n_test = size(test_norm, 1);
    preds = zeros(n_test, 1);
    scores = zeros(n_test, 1); % NUEVO: Almacena el score continuo de Sepsis

    for i = 1:n_test
        distancias = sum(abs(train_norm - test_norm(i, :)), 2);
        [dists, idx] = sort(distancias);

        pesos = 1 ./ (dists(1:k) + 1e-5);
        etiquetas_vecinos = labels(idx(1:k));

        fuerza_total = sum(pesos);
        fuerza_sepsis = sum(pesos(etiquetas_vecinos == 2));

        % Relación de fuerza como probabilidad/score continuo
        scores(i) = fuerza_sepsis / fuerza_total;

        if scores(i) >= umbral
            preds(i) = 2; % Sepsis
        else
            preds(i) = 1; % SIRS
        end
    end
end

% =========================================================================
% 3. FASE 1: PROCESAMIENTO Y ENTRENAMIENTO MULTIDIMENSIONAL
% =========================================================================
fprintf('--- FASE 1: Procesando Base de Conocimientos (100%% Variables) ---\n');

try
    data_sirs_tr   = dlmread('SIRS_train_FINAL.csv', ',', 1, 0);
    data_sepsis_tr = dlmread('Sepsis_train_FINAL.csv', ',', 1, 0);
catch
    fprintf('ERROR: No se pudieron leer los archivos CSV de entrenamiento.\n'); return;
end

X_train_raw = [data_sirs_tr(:, 2:end); data_sepsis_tr(:, 2:end)];
y_train     = [ones(size(data_sirs_tr, 1), 1); 2 * ones(size(data_sepsis_tr, 1), 1)];

fprintf(' Matriz de entrenamiento cargada correctamente.\n');
fprintf(' Dimensiones del espacio geométrico: %d pacientes x %d variables.\n', ...
        size(X_train_raw, 1), size(X_train_raw, 2));

mu = mean(X_train_raw);
sigma = std(X_train_raw);
sigma(sigma == 0) = 1;
X_train_norm = (X_train_raw - mu) ./ sigma;

save('modelo_knn_campeon.mat', 'X_train_norm', 'y_train', 'mu', 'sigma');
fprintf(' Resumen estadístico estabilizado y modelo exportado con éxito.\n\n');

% =========================================================================
% 4. FASE 2: CLASIFICACIÓN DE CASOS DE PRUEBA (VALIDACIÓN DE RENDIMIENTO)
% =========================================================================
fprintf('--- FASE 2: Evaluando Nuevos Pacientes en el Espacio Normalizado ---\n');

try
    test_sirs   = dlmread('SIRS_test_FINAL.csv', ',', 1, 0);
    test_sepsis = dlmread('Sepsis_test_FINAL.csv', ',', 1, 0);
catch
    fprintf('ERROR: No se pudieron leer los archivos CSV de prueba.\n'); return;
end

X_test_raw = [test_sirs(:, 2:end); test_sepsis(:, 2:end)];
y_real     = [ones(size(test_sirs, 1), 1); 2 * ones(size(test_sepsis, 1), 1)];

X_test_norm = (X_test_raw - mu) ./ sigma;

k_optimo      = 31;
umbral_optimo = 0.39;

fprintf(' Ejecutando inferencia médica con K = %d y Umbral = %.2f...\n', k_optimo, umbral_optimo);
% Recibimos tanto predicciones como scores continuos
[preds, scores_knn] = mi_knn_nucleo_campeon(X_test_norm, X_train_norm, y_train, k_optimo, umbral_optimo);

% =========================================================================
% 5. CÁLCULO E INFORME DE AUDITORÍA (MATRIZ DE CONFUSIÓN Y MÉTRICAS)
% =========================================================================
total_reales_sirs = sum(y_real == 1);
sirs_correcto     = sum(preds(y_real == 1) == 1);
sirs_incorrecto   = sum(preds(y_real == 1) == 2);

total_reales_seps = sum(y_real == 2);
seps_correcto     = sum(preds(y_real == 2) == 2);
seps_incorrecto   = sum(preds(y_real == 2) == 1);

accuracy          = (sum(preds == y_real) / length(y_real)) * 100;
recall            = (seps_correcto / total_reales_seps) * 100;
especificidad     = (sirs_correcto / total_reales_sirs) * 100;

total_predichos_seps = sirs_incorrecto + seps_correcto;
if total_predichos_seps > 0
    precision_clinica = (seps_correcto / total_predichos_seps) * 100;
else
    precision_clinica = 0;
end

if (precision_clinica + recall) > 0
    f1_score = 2 * (precision_clinica * recall) / (precision_clinica + recall);
else
    f1_score = 0;
end

% Calcular AUC original mediante método probabilístico robusto por rangos
% Homologamos temporalmente a: SIRS = 0, Sepsis = 1
y_true_bin = zeros(length(y_real), 1);
y_true_bin(y_real == 2) = 1;

pos_scores = scores_knn(y_true_bin == 1);
neg_scores = scores_knn(y_true_bin == 0);
num_pares_correctos = sum(sum(pos_scores > neg_scores')) + 0.5 * sum(sum(pos_scores == neg_scores'));
auc_val = num_pares_correctos / (length(pos_scores) * length(neg_scores));

% =========================================================================
% 6. DESPLIEGUE VISUAL DE RESULTADOS EN CONSOLA (MÉTRICAS PUNTUALES)
% =========================================================================
fprintf('\n===============================================================\n');
fprintf('          MATRIZ DE CONFUSIÓN Y REPORTE DE CALIDAD\n');
fprintf('===============================================================\n');
fprintf(' CONFIGURACIÓN MÁXIMA: K = %d | Umbral de Sospecha = %.2f\n', k_optimo, umbral_optimo);
fprintf('---------------------------------------------------------------\n\n');

fprintf('                      PREDICCIÓN ALGORITMO\n');
fprintf('                     SIRS (Clase 1)     SEPSIS (Clase 2)\n');
fprintf('                  +------------------+------------------+\n');
fprintf(' REAL: SIRS       |       %4d         |       %4d         |\n', sirs_correcto, sirs_incorrecto);
fprintf('                  +------------------+------------------+\n');
fprintf(' REAL: SEPSIS     |       %4d         |       %4d         |\n', seps_incorrecto, seps_correcto);
fprintf('                  +------------------+------------------+\n\n');

% =========================================================================
%   NUEVO: CÓDIGO DE BOOTSTRAPPING PARA KNN (1000 ITERACIONES - 95% CI)
% =========================================================================
% Homologamos variables a vectores binarios puros (0 y 1)
y_pred_bin = zeros(length(preds), 1);
y_pred_bin(preds == 2) = 1;

n_test = length(y_true_bin);

B = 1000;
boot_acc = zeros(B, 1);
boot_f1  = zeros(B, 1);
boot_auc = zeros(B, 1);

fprintf('Calculando Bootstrap para el Modelo KNN (1000 iteraciones)... Por favor espera.\n');

for b = 1:B
    % Muestreo aleatorio con reemplazo indexado al set de prueba
    idx = randi(n_test, n_test, 1);

    sample_true   = y_true_bin(idx);
    sample_pred   = y_pred_bin(idx);
    sample_scores = scores_knn(idx);

    % Calcular la matriz de confusión para la muestra b
    tp_b = sum((sample_true == 1) & (sample_pred == 1));
    tn_b = sum((sample_true == 0) & (sample_pred == 0));
    fp_b = sum((sample_true == 0) & (sample_pred == 1));
    fn_b = sum((sample_true == 1) & (sample_pred == 0));

    % Métrica Exactitud (Accuracy) de la iteración b
    boot_acc(b) = (tp_b + tn_b) / n_test;

    % Métrica F1-Score de la iteración b
    if (tp_b + fp_b) > 0, pres_b = tp_b / (tp_b + fp_b); else, pres_b = 0; end
    if (tp_b + fn_b) > 0, rec_b  = tp_b / (tp_b + fn_b); else, rec_b = 0; end

    if (pres_b + rec_b) > 0
        boot_f1(b) = 2 * (pres_b * rec_b) / (pres_b + rec_b);
    else
        boot_f1(b) = 0;
    end

    % Métrica AUC por rangos de Wilcoxon-Mann-Whitney de la muestra b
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

% Extracción de los percentiles del Intervalo de Confianza del 95%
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
fprintf('---------------------------------------------------------------\n');
fprintf('ANÁLISIS DE EFICIENCIA CLÍNICA Y CONTROL DE SESGO (CON 95%% CI):\n');
fprintf('---------------------------------------------------------------\n');
fprintf('Exactitud (Accuracy):  %.2f%%\n', accuracy);
fprintf('Exactitud 95%% CI:      [%.2f%%, %.2f%%]\n', ci_acc(1), ci_acc(2));
fprintf('---------------------------------------------------------------\n');
fprintf('Precisión:              %.2f%%\n', precision_clinica);
fprintf('Sensibilidad (Recall): %.2f%%\n', recall);
fprintf('Especificidad:          %.2f%%\n', especificidad);
fprintf('---------------------------------------------------------------\n');
fprintf('F1-Score actual:        %.4f\n', f1_score / 100);
fprintf('F1-Score 95%% CI:        [%.4f, %.4f]\n', ci_f1(1)/100, ci_f1(2)/100);
fprintf('---------------------------------------------------------------\n');
fprintf('AUC actual:             %.4f\n', auc_val);
fprintf('AUC 95%% CI:             [%.3f, %.3f]\n', ci_auc(1), ci_auc(2));
fprintf('===============================================================\n\n');
