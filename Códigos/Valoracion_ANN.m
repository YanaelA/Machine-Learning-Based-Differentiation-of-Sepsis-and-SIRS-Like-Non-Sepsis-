clc; clear all;

% 1. Ubicarse en la carpeta y cargar la red
cd 'C:\Users\alan0\Documents\adqui'
load('red_uwu.mat');

% 2. Cargar los datos de test
test_bien_raw = csvread('Sepsis_test_FINAL.csv', 1, 0);
test_mal_raw = csvread('SIRS_test_FINAL.csv', 1, 0);

Test_Bien = test_bien_raw(:, 2:55);
Test_Mal = test_mal_raw(:, 2:55);

% 3. Normalizar
ymax = 1; ymin = 0.1;
Norm_bien_test = ((ymax - ymin) * (Test_Bien - red.valMin)) ./ (red.valMax - red.valMin) + ymin;
Norm_mal_test = ((ymax - ymin) * (Test_Mal - red.valMin)) ./ (red.valMax - red.valMin) + ymin;

% Función Softmax
s_max = @(z) exp(z - max(z, [], 1)) / sum(exp(z - max(z, [], 1)), 1);

% 4. Métricas
TP = 0; FN = 0; TN = 0; FP = 0;

% Evaluar Sepsis
for i = 1:size(Norm_bien_test, 1)
    a1 = tanh(red.W1 * Norm_bien_test(i,:)' + red.b1);
    a2 = s_max(red.W2 * a1 + red.b2);
    if (a2(1) > a2(2)), TP = TP + 1; else, FN = FN + 1; end
end

% Evaluar SIRS
for i = 1:size(Norm_mal_test, 1)
    a1 = tanh(red.W1 * Norm_mal_test(i,:)' + red.b1);
    a2 = s_max(red.W2 * a1 + red.b2);
    if (a2(2) > a2(1)), TN = TN + 1; else, FP = FP + 1; end
end

% 5. Cálculos Finales
Precision_val = (TP / (FP + TP)) * 100;
Exactitud = ((TP + TN) / (TN + TP + FP + FN)) * 100;
Recall = (TP / (TP + FN)) * 100;
F1 = 2 * ((Precision_val * Recall) / (Precision_val + Recall));

fprintf('\n=== MÉTRICAS DE LA RED GUARDADA ===\n');
fprintf('Exactitud (Accuracy): %.2f%%\n', Exactitud);
fprintf('F1-Score: %.4f\n', F1/100);
fprintf('Sensibilidad (Recall): %.2f%%\n', Recall);
fprintf('Precisión: %.2f%%\n', Precision_val);
fprintf('===================================\n');
