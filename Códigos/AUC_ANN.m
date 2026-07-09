clc; close all; clear all;

fprintf('============================================================\n');
fprintf('     CÁLCULO DE AUC DIRECTO DESDE RED ENTRENADA (.MAT)\n');
fprintf('============================================================\n\n');

% 1. CARGAR LA RED PREVIAMENTE ENTRENADA
if exist('red_uwu.mat', 'file')
    load('red_uwu.mat');
    fprintf('-> Archivo "red_uwu.mat" cargado exitosamente.\n\n');
else
    error('Error: No se encontró el archivo "red_uwu.mat". Asegúrate de que esté en la misma carpeta.');
end

% Extraer variables de la estructura guardada
W1 = red.W1; b1 = red.b1; W2 = red.W2; b2 = red.b2;
valMin = red.valMin; valMax = red.valMax;
ymax = red.ymax; ymin = red.ymin;

% Función Softmax local
function A = softmax(Z)
    expZ = exp(Z - max(Z, [], 1));
    A = expZ ./ sum(expZ, 1);
end

% 2. CARGA DE DATOS DE PRUEBA (TEST 30%)
fprintf('Cargando datos de validación externos...\n');
test_bien_raw = csvread('Sepsis_test_FINAL.csv', 1, 0);
test_mal_raw = csvread('SIRS_test_FINAL.csv', 1, 0);

% 3. NORMALIZACIÓN CON LOS MISMOS PARÁMETROS DEL ENTRENAMIENTO
Norm_bien_test = ((ymax - ymin) * (test_bien_raw(:, 2:55) - valMin)) ./ (valMax - valMin) + ymin;
Norm_mal_test = ((ymax - ymin) * (test_mal_raw(:, 2:55) - valMin)) ./ (valMax - valMin) + ymin;

N_bien = size(Norm_bien_test, 1);
N_mal = size(Norm_mal_test, 1);

y_real = [ones(N_bien, 1); zeros(N_mal, 1)]; % 1: Sepsis, 0: SIRS
scores_sepsis = zeros(N_bien + N_mal, 1);

TP = 0; FP = 0; TN = 0; FN = 0;

% 4. PASADA FORWARD EN EL SET DE TEST (PROBABILIDADES CONTINUAS)
for i = 1:N_bien
    a2 = softmax(W2 * tanh(W1 * Norm_bien_test(i,:)' + b1) + b2);
    scores_sepsis(i) = a2(1);
    if (a2(1) > a2(2)), TP = TP + 1; else, FN = FN + 1; end
end

for i = 1:N_mal
    a2 = softmax(W2 * tanh(W1 * Norm_mal_test(i,:)' + b1) + b2);
    scores_sepsis(N_bien + i) = a2(1);
    if (a2(2) > a2(1)), TN = TN + 1; else, FP = FP + 1; end
end

% 5. CÁLCULO VECTORIZADO DE LA CURVA ROC Y EL AUC
[scores_ordenados, idx_orden] = sort(scores_sepsis, 'descend');
y_real_ordenado = y_real(idx_orden);

P_total = sum(y_real == 1);
N_total = sum(y_real == 0);

tpr = [0]; fpr = [0];
tp_acum = 0; fp_acum = 0;

for idx = 1:length(y_real_ordenado)
    if y_real_ordenado(idx) == 1
        tp_acum = tp_acum + 1;
    else
        fp_acum = fp_acum + 1;
    end
    tpr = [tpr; tp_acum / P_total];
    fpr = [fpr; fp_acum / N_total];
end

% Regla del trapecio para el área geométrica
AUC = 0;
for k = 2:length(fpr)
    AUC = AUC + (fpr(k) - fpr(k-1)) * (tpr(k) + tpr(k-1)) / 2;
end

% Métricas adicionales de rendimiento estático
Exactitud = ((TP + TN) / (TN + TP + FP + FN)) * 100;
Precision_F = (TP / (FP + TP)) * 100;
Recall = (TP / (TP + FN)) * 100;
F1 = 2 * ((Precision_F * Recall) / (Precision_F + Recall));

% 6. DESPLIEGUE DE REPORTES EN CONSOLA
fprintf('\n============================================================\n');
fprintf('                 MÉTRICAS CLÍNICAS DE EVALUACIÓN\n');
fprintf('------------------------------------------------------------\n');
fprintf(' Exactitud General:  %.2f %%\n', Exactitud);
fprintf(' Sensibilidad (Recall): %.2f %%\n', Recall);
fprintf(' Precisión F-Score:  %.2f %%\n', Precision_F);
fprintf(' F1-Score Consolidado: %.2f\n', F1);
fprintf('------------------------------------------------------------\n');
fprintf(' Área Bajo la Curva (AUC): %.4f\n', AUC);
fprintf('============================================================\n\n');

% 7. DISTRIBUCIÓN GRÁFICA DE LA CURVA ROC
figure(1);
plot(fpr, tpr, 'g-', 'LineWidth', 2.5); hold on;
plot([0 1], [0 1], 'r--', 'LineWidth', 1.5);
xlabel('Tasa de Falsos Positivos (1 - Especificidad)');
ylabel('Tasa de Verdaderos Positivos (Sensibilidad)');
title(sprintf('Curva ROC de la Red Neuronal Cargada (AUC = %.4f)', AUC));
legend('Red Cargada (.MAT)', 'Clasificador Aleatorio (AUC = 0.50)', 'Location', 'SouthEast');
grid on;
