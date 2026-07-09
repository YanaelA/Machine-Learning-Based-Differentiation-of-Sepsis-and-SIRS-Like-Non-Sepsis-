clc; clear all;

% 1. Ubicarse en la carpeta y cargar la red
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

% =========================================================================
% OBTENCIÓN VECTORIZADA DE PREDICCIONES Y SCORES PARA EL BOOTSTRAP
% =========================================================================
n_sepsis = size(Norm_bien_test, 1);
n_sirs   = size(Norm_mal_test, 1);

% Vectores para consolidar los resultados individuales
y_true_bin    = [ones(n_sepsis, 1); zeros(n_sirs, 1)]; % Sepsis = 1, SIRS = 0
y_pred_bin    = zeros(n_sepsis + n_sirs, 1);
scores_sepsis = zeros(n_sepsis + n_sirs, 1);

TP = 0; FN = 0; TN = 0; FP = 0;

% Evaluar Sepsis (Reales Positivos)
for i = 1:n_sepsis
    a1 = tanh(red.W1 * Norm_bien_test(i,:)' + red.b1);
    a2 = s_max(red.W2 * a1 + red.b2);

    scores_sepsis(i) = a2(1); % Guardamos la probabilidad de Sepsis
    if (a2(1) > a2(2))
        TP = TP + 1;
        y_pred_bin(i) = 1;
    else
        FN = FN + 1;
        y_pred_bin(i) = 0;
    end
end

% Evaluar SIRS (Reales Negativos)
for i = 1:n_sirs
    idx = n_sepsis + i;
    a1 = tanh(red.W1 * Norm_mal_test(i,:)' + red.b1);
    a2 = s_max(red.W2 * a1 + red.b2);

    scores_sepsis(idx) = a2(1); % Guardamos la probabilidad de Sepsis
    if (a2(2) > a2(1))
        TN = TN + 1;
        y_pred_bin(idx) = 0;
    else
        FP = FP + 1;
        y_pred_bin(idx) = 1;
    end
end

% Cálculos Estadísticos Puntuales
Precision_val = (TP / (FP + TP)) * 100;
Exactitud     = ((TP + TN) / (TN + TP + FP + FN)) * 100;
Recall        = (TP / (TP + FN)) * 100;
Especificidad = (TN / (TN + FP)) * 100;
F1            = 2 * ((Precision_val * Recall) / (Precision_val + Recall));

% Calcular AUC global mediante método probabilístico robusto
pos_scores = scores_sepsis(y_true_bin == 1);
neg_scores = scores_sepsis(y_true_bin == 0);
num_pares_correctos = sum(sum(pos_scores > neg_scores')) + 0.5 * sum(sum(pos_scores == neg_scores'));
auc_val = num_pares_correctos / (length(pos_scores) * length(neg_scores));

% =========================================================================
%   CÓDIGO DE BOOTSTRAPPING PARA LA ANN (1000 ITERACIONES - 95% CI)
% =========================================================================
n_test = length(y_true_bin);

B = 1000;
boot_acc = zeros(B, 1);
boot_f1  = zeros(B, 1);
boot_auc = zeros(B, 1);

fprintf('Calculando Bootstrap para la Red Neuronal (1000 iteraciones)... Por favor espera.\n');

for b = 1:B
    % Muestreo aleatorio con reemplazo indexado al tamaño del set de prueba
    idx = randi(n_test, n_test, 1);

    sample_true   = y_true_bin(idx);
    sample_pred   = y_pred_bin(idx);
    sample_scores = scores_sepsis(idx);

    % Calcular matriz de confusión de la muestra b
    tp_b = sum((sample_true == 1) & (sample_pred == 1));
    tn_b = sum((sample_true == 0) & (sample_pred == 0));
    fp_b = sum((sample_true == 0) & (sample_pred == 1));
    fn_b = sum((sample_true == 1) & (sample_pred == 0));

    % Métrica de exactitud
    boot_acc(b) = (tp_b + tn_b) / n_test;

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
fprintf('             METRICAS DE EVALUACION FINAL (ANN)         \n');
fprintf('========================================================\n');
fprintf('Exactitud (Accuracy):  %.2f%%\n', Exactitud);
fprintf('Exactitud 95%% CI:      [%.2f%%, %.2f%%]\n', ci_acc(1), ci_acc(2));
fprintf('--------------------------------------------------------\n');
fprintf('Precisión:              %.2f%%\n', Precision_val);
fprintf('Sensibilidad (Recall): %.2f%%\n', Recall);
fprintf('Especificidad:          %.2f%%\n', Especificidad);
fprintf('--------------------------------------------------------\n');
fprintf('F1-Score actual:        %.4f\n', F1 / 100);
fprintf('F1-Score 95%% CI:        [%.4f, %.4f]\n', ci_f1(1)/100, ci_f1(2)/100);
fprintf('--------------------------------------------------------\n');
fprintf('AUC actual:             %.4f\n', auc_val);
fprintf('AUC 95%% CI:             [%.3f, %.3f]\n', ci_auc(1), ci_auc(2));
fprintf('========================================================\n\n');
