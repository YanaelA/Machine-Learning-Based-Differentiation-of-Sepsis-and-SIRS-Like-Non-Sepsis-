% =========================================================================
% SCRIPT 2: CLASIFICADOR Y EVALUACIÓN CON INTERVALOS DE CONFIANZA (95% CI)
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

TN = matriz_confusion(1, 1);
FP = matriz_confusion(1, 2);
FN = matriz_confusion(2, 1);
TP = matriz_confusion(2, 2);

% Fórmulas estadísticas de rendimiento puntual
presicion      = TP / (TP + FP);
recall         = TP / (TP + FN);
especificidad  = TN / (TN + FP);
f1_score       = 2 * (presicion * recall) / (presicion + recall);
exactitud      = (TP + TN) / (TP + TN + FP + FN);

% Calcular AUC original mediante método probabilístico robusto
pos_scores = valores_decision(Y_test == 1, 1);
neg_scores = valores_decision(Y_test == 0, 1);

if mean(pos_scores) < mean(neg_scores)
    pos_scores = -pos_scores;
    neg_scores = -neg_scores;
end

num_pares_correctos = sum(sum(pos_scores > neg_scores')) + 0.5 * sum(sum(pos_scores == neg_scores'));
auc_val = num_pares_correctos / (length(pos_scores) * length(neg_scores));

% =========================================================================
%   NUEVO: CÓDIGO DE BOOTSTRAPPING PARA SVM (1000 ITERACIONES - 95% CI)
% =========================================================================

% Homologamos las variables para el remuestreo de forma limpia
y_true_bin = Y_test;
y_pred_bin = predicciones;
score_svm  = valores_decision;

n_test = length(y_true_bin);

% Configuración del Bootstrap
B = 1000;
boot_acc = zeros(B, 1);
boot_f1  = zeros(B, 1);
boot_auc = zeros(B, 1);

fprintf('Calculando Bootstrap para el modelo SVM (1000 iteraciones)... Por favor espera.\n');

for b = 1:B
    % Muestreo aleatorio con reemplazo indexado al tamaño del set de prueba
    idx = randi(n_test, n_test, 1);

    sample_true   = y_true_bin(idx);
    sample_pred   = y_pred_bin(idx);
    sample_scores = score_svm(idx);

    % Calcular la matriz de confusión para la muestra aleatoria b
    tp_b = sum((sample_true == 1) & (sample_pred == 1));
    tn_b = sum((sample_true == 0) & (sample_pred == 0));
    fp_b = sum((sample_true == 0) & (sample_pred == 1));
    fn_b = sum((sample_true == 1) & (sample_pred == 0));

    % Métricas de la iteración b
    boot_acc(b) = (tp_b + tn_b) / n_test;

    if (tp_b + fp_b) > 0, pres_b = tp_b / (tp_b + fp_b); else, pres_b = 0; end
    if (tp_b + fn_b) > 0, rec_b  = tp_b / (tp_b + fn_b); else, rec_b = 0; end

    if (pres_b + rec_b) > 0
        boot_f1(b) = 2 * (pres_b * rec_b) / (pres_b + rec_b);
    else
        boot_f1(b) = 0;
    end

    % AUC mediante el estadístico de rangos Wilcoxon-Mann-Whitney para la muestra
    pos_scores_b = sample_scores(sample_true == 1);
    neg_scores_b = sample_scores(sample_true == 0);
    n_pos = length(pos_scores_b);
    n_neg = length(neg_scores_b);

    if n_pos > 0 && n_neg > 0
        if mean(pos_scores_b) < mean(neg_scores_b)
            pos_scores_b = -pos_scores_b;
            neg_scores_b = -neg_scores_b;
        end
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
printf('\n========================================================\n');
printf('             METRICAS DE EVALUACION FINAL               \n');
printf('========================================================\n');
printf('Exactitud (Accuracy):  %.2f%%\n', exactitud * 100);
printf('Exactitud 95%% CI:      [%.2f%%, %.2f%%]\n', ci_acc(1), ci_acc(2));
printf('--------------------------------------------------------\n');
printf('Presicion:              %.2f%%\n', presicion * 100);
printf('Recall (Sensibilidad): %.2f%%\n', recall * 100);
printf('Especificidad:          %.2f%%\n', especificidad * 100);
printf('--------------------------------------------------------\n');
printf('F1-Score actual:        %.4f\n', f1_score);
printf('F1-Score 95%% CI:        [%.4f, %.4f]\n', ci_f1(1)/100, ci_f1(2)/100);
printf('--------------------------------------------------------\n');
printf('AUC actual:             %.4f\n', auc_val);
printf('AUC 95%% CI:             [%.3f, %.3f]\n', ci_auc(1), ci_auc(2));
printf('========================================================\n\n');
