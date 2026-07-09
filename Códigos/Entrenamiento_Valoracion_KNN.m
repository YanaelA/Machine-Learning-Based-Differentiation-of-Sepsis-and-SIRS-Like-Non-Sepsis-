clear all; clc;
more off;

% =========================================================================
% 1. CONFIGURACIÓN DE RUTA Y ENTORNO
% =========================================================================
mi_ruta = 'C:\canedo\proyectoknn\clases';
if ~exist(mi_ruta, 'dir')
    fprintf('ERROR CRÍTICO: La ruta especificada no existe: %s\n', mi_ruta);
    return;
end
cd(mi_ruta);
fprintf('===============================================================\n');
fprintf(' SISTEMA INTELIGENTE DE DIAGNÓSTICO BINARIO (SIRS vs SEPSIS)\n');
fprintf('===============================================================\n\n');

% =========================================================================
% 2. MOTOR KNN OPTIMIZADO (Distancia Manhattan + Pesos + Umbral Crítico)
% =========================================================================
function preds = mi_knn_nucleo_campeon(test_norm, train_norm, labels, k, umbral)
    n_test = size(test_norm, 1);
    preds = zeros(n_test, 1);

    for i = 1:n_test
        distancias = sum(abs(train_norm - test_norm(i, :)), 2);
        [dists, idx] = sort(distancias);

        pesos = 1 ./ (dists(1:k) + 1e-5);
        etiquetas_vecinos = labels(idx(1:k));

        fuerza_total = sum(pesos);
        fuerza_sepsis = sum(pesos(etiquetas_vecinos == 2));

        if (fuerza_sepsis / fuerza_total) >= umbral
            preds(i) = 2;
        else
            preds(i) = 1;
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
preds = mi_knn_nucleo_campeon(X_test_norm, X_train_norm, y_train, k_optimo, umbral_optimo);

% =========================================================================
% 5. CÁLCULO E INFORME DE AUDITORÍA (MATRIZ DE CONFUSIÓN Y MÉTRICAS)
% =========================================================================

total_reales_sirs = sum(y_real == 1);
sirs_correcto     = sum(preds(y_real == 1) == 1);
sirs_incorrecto   = sum(preds(y_real == 1) == 2);


total_reales_seps = sum(y_real == 2);
seps_correcto     = sum(preds(y_real == 2) == 2);
seps_incorrecto   = sum(preds(y_real == 2) == 1);


accuracy = (sum(preds == y_real) / length(y_real)) * 100;


recall = (seps_correcto / total_reales_seps) * 100;


especificidad = (sirs_correcto / total_reales_sirs) * 100;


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

% =========================================================================
% 6. DESPLIEGUE VISUAL DE RESULTADOS EN CONSOLA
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

fprintf('---------------------------------------------------------------\n');
fprintf('ANÁLISIS DE EFICIENCIA CLÍNICA Y CONTROL DE SESGO:\n');
fprintf('  - ACCURACY (Precisión Global):          %.2f%%\n', accuracy);
fprintf('  - RECALL / SENSIBILIDAD (Sepsis):       %.2f%% (%d/%d)\n', recall, seps_correcto, total_reales_seps);
fprintf('  - PRECISION (Valor Predictivo Sepsis):  %.2f%%\n', precision_clinica);
fprintf('  - F1-SCORE (Balance Armónico):          %.2f%%\n', f1_score);
fprintf('  - ESPECIFICIDAD (Eficiencia en SIRS):   %.2f%% (%d/%d)\n', especificidad, sirs_correcto, total_reales_sirs);
fprintf('---------------------------------------------------------------\n');
