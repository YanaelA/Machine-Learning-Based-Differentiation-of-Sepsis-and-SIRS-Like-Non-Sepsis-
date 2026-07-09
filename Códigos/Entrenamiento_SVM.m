% =========================================================================
% SCRIPT 1: ENTRENAMIENTO SVM (SIRS VS SEPSIS)
% =========================================================================

printf('1. Cargando los datos de ENTRENAMIENTO (TRAIN)...\n');
sirs_train   = csvread('SIRS_train_FINAL.csv', 1, 0);
sepsis_train = csvread('Sepsis_train_FINAL.csv', 1, 0);

printf('2. Limpiando y asignando etiquetas...\n');
sirs_train(all(sirs_train == 0, 2), :) = [];
sepsis_train(all(sepsis_train == 0, 2), :) = [];

% Etiquetas: 0 = SIRS, 1 = Sepsis
datos_sirs   = [sirs_train(:, 2:end), zeros(size(sirs_train, 1), 1)];
datos_sepsis = [sepsis_train(:, 2:end), ones(size(sepsis_train, 1), 1)];

dataset_train = [datos_sirs; datos_sepsis];

printf('3. Barajando los datos de entrenamiento...\n');
dataset_train = dataset_train(randperm(size(dataset_train, 1)), :);

X_train = dataset_train(:, 1:end-1);
Y_train = dataset_train(:, end);
X_train(isnan(X_train)) = 0; % Quitar NaNs

printf('4. Calculando parámetros de normalización y aplicando...\n');
mu = mean(X_train);
sigma = std(X_train);
sigma(sigma == 0) = 1; % Evitar división por cero
X_train_norm = (X_train - repmat(mu, size(X_train, 1), 1)) ./ repmat(sigma, size(X_train, 1), 1);

printf('5. Entrenando el modelo SVM...\n');
try
    % Hiperparámetros C=100 y g=0.001 son los mejores encontrados con BuscaHiperparametros2_0
    % c (costo) = equilibrio entre margen máximo y error de clasificación
    % g (gamma) = del kernel RBF, gamma pequeño hace que la influencia de cada punto de soporte sea más amplia
    modelo_svm = svmtrain(Y_train, X_train_norm, '-s 0 -t 2 -c 10 -g 0.01 -q');
    printf('¡Modelo entrenado con éxito!\n');
catch
    printf('ERROR: No se pudo ejecutar svmtrain.\n');
    return;
end

% =========================================================================
% EVALUACIÓN DEL ENTRENAMIENTO (MÉTRICAS GLOBALES)
% =========================================================================
printf('\n6. Calculando métricas de entrenamiento...\n');
[predicciones, ~, ~] = svmpredict(Y_train, X_train_norm, modelo_svm, '-q');

% Construir Matriz de Confusión (2x2)
num_clases = 2;
matriz_confusion = zeros(num_clases, num_clases);
for i = 1:length(Y_train)
    fila_real = Y_train(i) + 1; % SIRS(0)=1, Sepsis(1)=2
    col_predicha = predicciones(i) + 1;
    matriz_confusion(fila_real, col_predicha) = matriz_confusion(fila_real, col_predicha) + 1;
end

% Extraer valores para la clase positiva (Sepsis, índice 2)
TP = matriz_confusion(2,2);   % Verdaderos positivos (Sepsis correcta)
FP = matriz_confusion(1,2);   % Falsos positivos (SIRS predicho como Sepsis)
FN = matriz_confusion(2,1);   % Falsos negativos (Sepsis predicho como SIRS)

% Calcular métricas globales
accuracy_global = sum(diag(matriz_confusion)) / sum(matriz_confusion(:)) * 100;

precision = TP / (TP + FP);
recall    = TP / (TP + FN);
f1_score  = 2 * (precision * recall) / (precision + recall);

% Mostrar resultados (únicos, no por clase)
printf('\n=== MÉTRICAS GLOBALES DE RENDIMIENTO (TRAIN) ===\n');
printf('Exactitud (Accuracy) Global: %.2f%%\n', accuracy_global);
printf('Precisión (Precision) Global: %.4f\n', precision);
printf('Recall (Sensibilidad) Global: %.4f\n', recall);
printf('F1-Score Global: %.4f\n', f1_score);

printf('AUC (Área Bajo la Curva): %.4f\n', auc_val);


printf('\n7. Guardando el modelo binario y parámetros en "modelo_sepsis_binario.mat"...\n');
save('modelo_sepsis_binario.mat', 'modelo_svm', 'mu', 'sigma');
printf('--> Entrenamiento finalizado.\n');
