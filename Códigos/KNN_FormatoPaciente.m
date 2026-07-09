clc; close all; clear all;

%% 1. CONFIGURACIÓN DE ARCHIVOS
archivo_paciente = 'p000003.csv';
archivo_modelo = 'modelo_knn_campeon.mat';

%% 2. LECTURA ROBUSTA DEL PACIENTE
if ~exist(archivo_paciente, 'file')
    error('El archivo %s no existe en el directorio actual.', archivo_paciente);
end

% Leer el contenido como texto plano
contenido = fileread(archivo_paciente);
lineas = strsplit(contenido, {'\n', '\r'});

% Filtrar líneas vacías o de puras comas residuales
lineas_validas = {};
for i = 1:length(lineas)
    t = strtrim(lineas{i});
    if ~isempty(t)
        t_sin_comas = strrep(t, ',', '');
        if ~isempty(strtrim(t_sin_comas))
            lineas_validas{end+1} = t;
        end
    end
end

% Extraer Datos Demográficos (Fila 2 de las válidas: Age, Gender, HospAdmTime)
metadatos_valores = regexp(lineas_validas{2}, ',', 'split');
Age = str2double(metadatos_valores{1});
Gender = str2double(metadatos_valores{2});
HospAdmTime = str2double(metadatos_valores{3});

% Ubicar dinámicamente la fila de los encabezados de las series temporales
idx_variables = 0;
for i = 1:length(lineas_validas)
    if ~isempty(strfind(lineas_validas{i}, 'HR')) && ~isempty(strfind(lineas_validas{i}, 'O2Sat'))
        idx_variables = i;
        break;
    end
end

if idx_variables == 0
    error('No se encontró el encabezado clínico (HR, O2Sat...) en el archivo.');
end

% Extraer la matriz temporal hora por hora sin colapsar celdas vacías
datos_temporales = [];
for i = (idx_variables + 1):length(lineas_validas)
    if ~isempty(strfind(lineas_validas{i}, 'HR')) && ~isempty(strfind(lineas_validas{i}, 'O2Sat'))
        continue;
    end

    fila_celdas = regexp(lineas_validas{i}, ',', 'split');
    if length(fila_celdas) >= 13
        fila_num = NaN(1, 13);
        for j = 1:13
            val_str = strtrim(fila_celdas{j});
            if ~isempty(val_str)
                fila_num(j) = str2double(val_str);
            end
        end
        datos_temporales = [datos_temporales; fila_num];
    end
end

%% 3. CÁLCULO DE ESTADÍSTICOS (Orden estricto de la base de conocimientos)
estadisticos_mediciones = [];

for j = 1:13
    columna_actual = datos_temporales(:, j);
    valores_reales = columna_actual(~isnan(columna_actual));

    if isempty(valores_reales)
        v_mean = 0; v_std = 0; v_min = 0; v_max = 0;
    else
        v_mean = mean(valores_reales);
        v_std  = std(valores_reales);
        v_min  = min(valores_reales);
        v_max  = max(valores_reales);

        if isnan(v_std); v_std = 0; end
    end

    % Omitir el std exclusivo de Bilirubin_total (columna 9)
    if j == 9
        estadisticos_mediciones = [estadisticos_mediciones, v_mean, v_min, v_max];
    else
        estadisticos_mediciones = [estadisticos_mediciones, v_mean, v_std, v_min, v_max];
    end
end

%% 4. ENSAMBLAR EL VECTOR DE CARACTERÍSTICAS (54 Columnas)
X_paciente = [Age, Gender, HospAdmTime, estadisticos_mediciones];

%% 5. IMPRESIÓN DE LA TABLA DE ESTADÍSTICOS CALCULADOS
fprintf('\n=====================================================================\n');
fprintf('           ESTADÍSTICOS EXTRAÍDOS BASADOS EN EL HISTÓRICO\n');
fprintf('=====================================================================\n');
fprintf(' [Demográficos] Edad: %.2f | Género: %d | HospAdmTime: %.2f\n', Age, Gender, HospAdmTime);
fprintf('---------------------------------------------------------------------\n');
fprintf(' %-16s | %10s | %10s | %10s | %10s\n', 'Variable Clín.', 'Mean', 'Std', 'Min', 'Max');
fprintf('---------------------------------------------------------------------\n');

nombres_variables = {'HR', 'O2Sat', 'Temp', 'SBP', 'Resp', 'BaseExcess', 'FiO2', ...
                     'pH', 'Bilirubin_total', 'Creatinine', 'WBC', 'Platelets', 'Lactate'};

pos = 4;
for i = 1:length(nombres_variables)
    if i == 9
        fprintf(' %-16s | %10.2f | %10s | %10.2f | %10.2f\n', ...
                nombres_variables{i}, X_paciente(pos), 'N/A', X_paciente(pos+1), X_paciente(pos+2));
        pos = pos + 3;
    else
        fprintf(' %-16s | %10.2f | %10.2f | %10.2f | %10.2f\n', ...
                nombres_variables{i}, X_paciente(pos), X_paciente(pos+1), X_paciente(pos+2), X_paciente(pos+3));
        pos = pos + 4;
    end
end
fprintf('=====================================================================\n\n');

%% 6. CARGAR BASE DE CONOCIMIENTOS KNN CAMPEÓN
if ~exist(archivo_modelo, 'file')
    error('El archivo del modelo KNN "%s" no existe.', archivo_modelo);
end

load(archivo_modelo); % Carga X_train_norm, y_train, mu, sigma

%% 7. NORMALIZACIÓN MEDIANTE Z-SCORE (IDÉNTICA AL ENTRENAMIENTO KNN)
X_norm = (X_paciente - mu) ./ sigma;
X_norm(isnan(X_norm)) = 0; % En Z-score el valor neutral por defecto es 0 (la media)

%% 8. INFERENCIA CLÍNICA CON EL MOTOR KNN CAMPEÓN (K=31, Umbral=0.39)
k_optimo = 31;
umbral_optimo = 0.39;

% Calcular distancias de Manhattan (Norma L1) hacia toda la base de datos
distancias = sum(abs(X_train_norm - X_norm), 2);
[dists, idx] = sort(distancias);

% Extraer los K vecinos más cercanos y asignarles pesos ponderados inversos
dists_k = dists(1:k_optimo);
idx_k = idx(1:k_optimo);

pesos = 1 ./ (dists_k + 1e-5);
etiquetas_vecinos = y_train(idx_k);

% Medir la fuerza del diagnóstico
fuerza_total = sum(pesos);
fuerza_sepsis = sum(pesos(etiquetas_vecinos == 2));
fuerza_sirs = sum(pesos(etiquetas_vecinos == 1));

% Calcular ratios probabilisticos basados en la proximidad geométrica
porcentaje_sepsis = (fuerza_sepsis / fuerza_total) * 100;
porcentaje_sirs = (fuerza_sirs / fuerza_total) * 100;

%% 9. DESPLIEGUE CLÍNICO DEL RESULTADO
fprintf('=====================================================================\n');
fprintf('                 DIAGNÓSTICO PREDICTIVO DEL MOTOR KNN                \n');
fprintf('=====================================================================\n');
fprintf(' CONFIGURACIÓN GEOMÉTRICA: K = %d Vecinos | Umbral de Sospecha = %.2f\n', k_optimo, umbral_optimo);
fprintf('---------------------------------------------------------------------\n');
fprintf(' -> Distribución de Fuerza en el Espacio Multidimensional:\n');
fprintf('    [+] Índice de probabilidad de SEPSIS: %6.2f%%\n', porcentaje_sepsis);
fprintf('    [-] Índice de probabilidad de SIRS:   %6.2f%%\n', porcentaje_sirs);
fprintf('---------------------------------------------------------------------\n');

% Aplicación estricta del umbral de decisión clínica definido en tu entrenamiento (Fuerza >= 0.39 -> Sepsis)
if (fuerza_sepsis / fuerza_total) >= umbral_optimo
    fprintf(' CLASIFICACIÓN FINAL: ==> [ SEPSIS (Clase 2) ]\n');
    fprintf(' Estado: Alerta Roja. La densidad de vecinos críticos supera el umbral del %.0f%%.\n', umbral_optimo*100);
else
    fprintf(' CLASIFICACIÓN FINAL: ==> [ SIRS (Clase 1) ]\n');
    fprintf(' Estado: Estable / Síndrome de Respuesta Inflamatoria Sistémica No Infecciosa.\n');
end
fprintf('=====================================================================\n\n');
