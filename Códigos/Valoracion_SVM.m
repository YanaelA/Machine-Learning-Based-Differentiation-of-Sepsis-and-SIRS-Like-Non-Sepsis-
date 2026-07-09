% =========================================================================
% SCRIPT 2: CLASIFICADOR Y EVALUACIÓN (SOLO SIRS VS SEPSIS)
% =========================================================================

printf('1. Cargando el modelo entrenado...\n');

% Cargamos el SVM, el mu y el sigma del modelo BINARIO
load('modelo_sepsis_binario.mat');

printf('2. Cargando los datos de PRUEBA (TEST)...\n');
sirs_test   = csvread('SIRS_test_FINAL.csv', 1, 0);
sepsis_test = csvread('Sepsis_test_FINAL.csv', 1, 0);

printf('3. Limpiando y asignando etiquetas reales...\n');
sirs_test(all(sirs_test == 0, 2), :) = [];
sepsis_test(all(sepsis_test == 0, 2), :) = [];

% Preparamos los datos: SIRS = 0, Sepsis = 1
datos_sirs   = [sirs_test(:, 2:end), zeros(size(sirs_test, 1), 1)];
datos_sepsis = [sepsis_test(:, 2:end), ones(size(sepsis_test, 1), 1)];

dataset_test = [datos_sirs; datos_sepsis];

printf('4. Barajando a los nuevos pacientes para la evaluación...\n');
dataset_test = dataset_test(randperm(size(dataset_test, 1)), :);

X_test = dataset_test(:, 1:end-1);
Y_test = dataset_test(:, end); % Estas son las respuestas correctas
X_test(isnan(X_test)) = 0; % Quitar NaNs

printf('5. Normalizando los datos nuevos...\n');
% Usamos el mu y sigma del entrenamiento
X_test_norm = (X_test - repmat(mu, size(X_test, 1), 1)) ./ repmat(sigma, size(X_test, 1), 1);

printf('6. Poniendo a prueba al modelo...\n');
% Capturamos 'valores_decision' para el cálculo del AUC
[predicciones, accuracy, valores_decision] = svmpredict(Y_test, X_test_norm, modelo_svm, '-q');

% =========================================================================
% MATRIZ DE CONFUSIÓN (Con datos de TEST)
% =========================================================================
% Ahora la matriz es de 2x2
matriz_confusion = zeros(2, 2);
for i = 1:length(Y_test)
    fila_real = Y_test(i) + 1;           % SIRS(0)=1, Sepsis(1)=2
    col_predicha = predicciones(i) + 1;
    matriz_confusion(fila_real, col_predicha) = matriz_confusion(fila_real, col_predicha) + 1;
end

printf('\n==============================================\n');
printf('        MATRIZ DE CONFUSIÓN (DATOS TEST)       \n');
printf('==============================================\n');
printf('              | PRED: SIRS  | PRED: Sepsis|\n');
printf('REAL: SIRS    | %11d | %11d |\n', matriz_confusion(1,1), matriz_confusion(1,2));
printf('REAL: Sepsis  | %11d | %11d |\n', matriz_confusion(2,1), matriz_confusion(2,2));
printf('==============================================\n\n');

TN = matriz_confusion(1, 1); % Verdaderos Negativos (Real SIRS, Predicho SIRS)
FP = matriz_confusion(1, 2); % Falsos Positivos (Real SIRS, Predicho Sepsis)
FN = matriz_confusion(2, 1); % Falsos Negativos (Real Sepsis, Predicho SIRS)
TP = matriz_confusion(2, 2); % Verdaderos Positivos (Real Sepsis, Predicho Sepsis)

% Fórmulas estadísticas de rendimiento
presicion      = TP / (TP + FP);
recall         = TP / (TP + FN); % Es la Sensibilidad
especificidad  = TN / (TN + FP);
f1_score       = 2 * (presicion * recall) / (presicion + recall);
exactitud      = (TP + TN) / (TP + TN + FP + FN); % Es la Accuracy global

% AGREGADO: Calcular AUC mediante método probabilístico robusto
pos_scores = valores_decision(Y_test == 1, 1);
neg_scores = valores_decision(Y_test == 0, 1);

% Ajustar polaridad si LIBSVM ordenó las clases de manera inversa internamente
if mean(pos_scores) < mean(neg_scores)
    pos_scores = -pos_scores;
    neg_scores = -neg_scores;
end

% Cálculo basado en el estadístico Wilcoxon-Mann-Whitney
num_pares_correctos = sum(sum(pos_scores > neg_scores')) + 0.5 * sum(sum(pos_scores == neg_scores'));
auc_val = num_pares_correctos / (length(pos_scores) * length(neg_scores));

printf('================ METRICAS DE EVALUACION ================\n');
printf('Exactitud (Accuracy):  %.2f%%\n', exactitud * 100);
printf('Presicion:              %.2f%%\n', presicion * 100);
printf('Recall (Sensibilidad): %.2f%%\n', recall * 100);
printf('Especificidad:          %.2f%%\n', especificidad * 100);
printf('F1-Score:               %.4f\n', f1_score);
printf('AUC (Área Bajo la Curva): %.4f\n', auc_val);
printf('========================================================\n\n');
