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

    % Clasificación final según el umbral óptimo
    if prob_sepsis >= umbral_optimo
        y_pred(i) = 1; % Predice Sepsis
    else
        y_pred(i) = 0; % Predice SIRS
    end
end


% Matriz de confusión
TP = sum((y_real == 1) & (y_pred == 1)); % Verdaderos Positivos
TN = sum((y_real == 0) & (y_pred == 0)); % Verdaderos Negativos
FP = sum((y_real == 0) & (y_pred == 1)); % Falsos Positivos
FN = sum((y_real == 1) & (y_pred == 0)); % Falsos Negativos

% Metricas de evaluacion
exactitud     = (TP + TN) / num_pacientes * 100;
precision     = TP / (TP + FP) * 100;
recall        = TP / (TP + FN) * 100; % Sensibilidad
especificidad = TN / (TN + FP) * 100;

% Medida F1-Score
if (precision + recall) > 0
    f1_score = 2 * (precision * recall) / (precision + recall);
else
    f1_score = 0;
end

fprintf('                  RENDIMIENTO\n');
fprintf('--------------------------------------------------------------------\n');
fprintf(' Total Pacientes Evaluados : %d\n', num_pacientes);
fprintf(' Casos Reales de Sepsis    : %d\n', sum(y_real == 1));
fprintf(' Casos Reales de SIRS      : %d\n', sum(y_real == 0));
fprintf('--------------------------------------------------------------------\n');
fprintf(' MATRIZ DE CONFUSIÓN:\n');
fprintf('                      Predicho SIRS (0)   Predicho SEPSIS (1)\n');
fprintf('   Real SIRS   (0) :       %5d                 %5d\n', TN, FP);
fprintf('   Real SEPSIS (1) :       %5d                 %5d\n', FN, TP);
fprintf('--------------------------------------------------------------------\n');
fprintf(' MÉTRICAS:\n');
fprintf('   -> Exactitud             : %5.2f %%\n', exactitud);
fprintf('   -> Precisión             : %5.2f %%\n', precision);
fprintf('   -> Recall                : %5.2f %%\n', recall);
fprintf('   -> Especificidad         : %5.2f %%\n', especificidad);
fprintf('   -> F1-Score              : %5.2f %%\n', f1_score);
