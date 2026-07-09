clc; close all; clear all;

% 1. CARGA DE DATOS
bien_train_raw = csvread('Sepsis_train_FINAL.csv', 1, 0);
mal_train_raw = csvread('SIRS_train_FINAL.csv', 1, 0);

% 2. PREPARACIÓN DE MATRICES
Dt = 1246;
Bien = bien_train_raw(1:Dt, 2:55);
Mal = mal_train_raw(1:Dt, 2:55);

function A = softmax(Z)
    expZ = exp(Z - max(Z, [], 1));
    A = expZ ./ sum(expZ, 1);
end

% 3. NORMALIZACIÓN
datos = [Bien; Mal];
valMin = min(datos);
valMax = max(datos);
valMax(valMax == valMin) = valMin(valMax == valMin) + 1;

ymax = 1; ymin = 0.1;
Dato_norm = ((ymax - ymin) * (datos - valMin)) ./ (valMax - valMin) + ymin;

% Entradas y Salidas
input_raw = Dato_norm';
T_Bien = [ones(1, Dt); zeros(1, Dt)];
T_Mal = [zeros(1, Dt); ones(1, Dt)];
targets_raw = [T_Bien, T_Mal];

%BARAJADO
indices = randperm(size(input_raw, 2));
input = input_raw(:, indices);
targets = targets_raw(:, indices);

% 4. HIPERPARÁMETROS MEJORADOS
num_inputs = size(input, 1);
num_hidden = 20;
num_outputs = size(targets, 1);
learning_rate = 0.05;
epochs = 15000;
lambda = 0.04;
momentum = 0.9;

% Inicialización Xavier
W1 = randn(num_hidden, num_inputs) * sqrt(1/num_inputs);
b1 = zeros(num_hidden, 1);
W2 = randn(num_outputs, num_hidden) * sqrt(1/num_hidden);
b2 = zeros(num_outputs, 1);

vW1 = zeros(size(W1)); vW2 = zeros(size(W2));
vb1 = zeros(size(b1)); vb2 = zeros(size(b2));

% 5. ENTRENAMIENTO
for epoch = 1:epochs
    if mod(epoch, 4000) == 0
        learning_rate = learning_rate * 0.5;
    end

    % Forward
    Z1 = W1 * input + b1;
    A1 = tanh(Z1);
    Z2 = W2 * A1 + b2;
    A2 = softmax(Z2);

    % Backpropagation
    m = size(targets, 2);
    dZ2 = A2 - targets;
    dW2 = dZ2 * A1';
    db2 = sum(dZ2, 2);

    dA1 = W2' * dZ2;
    dZ1 = dA1 .* (1 - A1.^2);
    dW1 = dZ1 * input';
    db1 = sum(dZ1, 2);

    % Actualización con MOMENTO y LAMBDA
    vW2 = (momentum * vW2) - (learning_rate * (dW2/m + (lambda/m) * W2));
    vW1 = (momentum * vW1) - (learning_rate * (dW1/m + (lambda/m) * W1));
    vb2 = (momentum * vb2) - (learning_rate * (db2/m));
    vb1 = (momentum * vb1) - (learning_rate * (db1/m));

    W2 = W2 + vW2;
    W1 = W1 + vW1;
    b2 = b2 + vb2;
    b1 = b1 + vb1;

    if mod(epoch, 1000) == 0
        loss = -sum(sum(targets .* log(A2 + 1e-9))) / m;
        fprintf('Epoch %d, Loss: %.4f, LR: %.4f\n', epoch, loss, learning_rate);
    end
end

% 6. EVALUACIÓN
test_bien_raw = csvread('Sepsis_test_FINAL.csv', 1, 0);
test_mal_raw = csvread('SIRS_test_FINAL.csv', 1, 0);

Norm_bien_test = ((ymax - ymin) * (test_bien_raw(:, 2:55) - valMin)) ./ (valMax - valMin) + ymin;
Norm_mal_test = ((ymax - ymin) * (test_mal_raw(:, 2:55) - valMin)) ./ (valMax - valMin) + ymin;

TP = 0; FP = 0; TN = 0; FN = 0;

for i = 1:size(Norm_bien_test, 1)
    a2 = softmax(W2 * tanh(W1 * Norm_bien_test(i,:)' + b1) + b2);
    if (a2(1) > a2(2)), TP = TP + 1; else, FN = FN + 1; end
end
for i = 1:size(Norm_mal_test, 1)
    a2 = softmax(W2 * tanh(W1 * Norm_mal_test(i,:)' + b1) + b2);
    if (a2(2) > a2(1)), TN = TN + 1; else, FP = FP + 1; end
end

% Métricas
Exactitud = ((TP + TN) / (TN + TP + FP + FN)) * 100;
Precision_F = (TP / (FP + TP)) * 100;
Recall = (TP / (TP + FN)) * 100;
F1 = 2 * ((Precision_F * Recall) / (Precision_F + Recall));

fprintf('\n--- RESULTADOS MEJORADOS ---\n');
fprintf('Exactitud: %.2f%%\n', Exactitud);
fprintf('F1-Score: %.2f\n', F1);

% 7. GUARDAR RED
red.W1 = W1; red.b1 = b1; red.W2 = W2; red.b2 = b2;
red.valMin = valMin; red.valMax = valMax;
red.ymax = ymax; red.ymin = ymin;

save('red_uwu.mat', 'red');
