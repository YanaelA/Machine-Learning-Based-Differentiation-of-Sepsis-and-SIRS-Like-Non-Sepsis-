clc; clear all; close all;

fprintf('     ENTRENAMIENTO BAYESIANO KDE \n');
%carga y limpieza de datos
function data = cargar_y_limpiar_csv(nombre_archivo, start_row, start_col)
    raw = dlmread(nombre_archivo, ',', start_row, 0);
    filas_validas = (raw(:, 2) > 0) & (~isnan(raw(:, 2)));
    data_filtrada = raw(filas_validas, :);
    data = data_filtrada(:, (start_col + 1):end);
end

function log_p = calc_log_kde(x_test, X_train, h)
    log_p = 0;
    for j = 1:columns(X_train)
        u = (X_train(:, j) - x_test(j)) / h(j);
        ker = exp(-0.5 * u.^2) ./ (sqrt(2 * pi) * h(j));
        p_feat = mean(ker);
        log_p = log_p + log(p_feat + 1e-8);
    end
end

function m = mi_nanmean(X)
    m = zeros(1, columns(X));
    for c = 1:columns(X)
        col_limpia = X(~isnan(X(:, c)) & (X(:, c) ~= 0), c);
        if isempty(col_limpia), m(c) = NaN; else m(c) = mean(col_limpia); end
    end
end

function s = mi_nanstd(X)
    s = zeros(1, columns(X));
    for c = 1:columns(X)
        col_limpia = X(~isnan(X(:, c)) & (X(:, c) ~= 0), c);
        if isempty(col_limpia) || length(col_limpia) < 2, s(c) = 0; else s(c) = std(col_limpia); end
    end
end

function mn = mi_nanmin(X)
    mn = zeros(1, columns(X));
    for c = 1:columns(X)
        col_limpia = X(~isnan(X(:, c)) & (X(:, c) ~= 0), c);
        if isempty(col_limpia), mn(c) = NaN; else mn(c) = min(col_limpia); end
    end
end

function mx = mi_nanmax(X)
    mx = zeros(1, columns(X));
    for c = 1:columns(X)
        col_limpia = X(~isnan(X(:, c)) & (X(:, c) ~= 0), c);
        if isempty(col_limpia), mx(c) = NaN; else mx(c) = max(col_limpia); end
    end
end

% Entrenamiento
file_sep_train = 'Sepsis_train_FINAL.csv';
file_sirs_train = 'SIRS_train_FINAL.csv';

fprintf('1. Entrenando motor KDE con base de datos\n');
train_sep_raw = cargar_y_limpiar_csv(file_sep_train, 1, 1);
train_sirs_raw = cargar_y_limpiar_csv(file_sirs_train, 1, 1);

columnas_clave = [1, 4, 12, 18, 20, 27, 43, 45, 48, 51];
train_sep_raw = train_sep_raw(:, columnas_clave);
train_sirs_raw = train_sirs_raw(:, columnas_clave);

cols_to_log = [7, 8, 10];
train_sep_raw(:, cols_to_log) = log(train_sep_raw(:, cols_to_log) + 1);
train_sirs_raw(:, cols_to_log) = log(train_sirs_raw(:, cols_to_log) + 1);

X_train_all = [train_sep_raw; train_sirs_raw];
med_global = median(X_train_all);
mad_global = median(abs(X_train_all - med_global)) * 1.4826;
mad_global(mad_global == 0) = 1e-6;

X_sep_norm = max(min((train_sep_raw - med_global) ./ mad_global, 3), -3);
X_sirs_norm = max(min((train_sirs_raw - med_global) ./ mad_global, 3), -3);

n_sep = rows(X_sep_norm);
n_sirs = rows(X_sirs_norm);

h_sep = 1.06 * std(X_sep_norm) * (n_sep^(-0.2)) * 1.5;
h_sirs = 1.06 * std(X_sirs_norm) * (n_sirs^(-0.2)) * 1.5;

p_sep = 0.50;
p_sirs = 0.50;
umbral_optimo = 0.501;

% Guardado dek entrenamiento de modelo
save('modelo_bayesiano.mat', ...
     'med_global', 'mad_global', ...
     'X_sep_norm', 'X_sirs_norm', ...
     'h_sep', 'h_sirs', ...
     'p_sep', 'p_sirs', ...
     'umbral_optimo', ...
     'columnas_clave', 'cols_to_log');

fprintf(' -> Modelo guardado en "modelo_entrenado.mat"\n');
