clc; close all; clear all;

%% 1. CONFIGURACIÓN DE ARCHIVOS
archivo_paciente = 'p000001.csv';
archivo_red = 'red_uwu.mat';

%% 2. LECTURA ROBUSTA ADAPTADA A LA ESTRUCTURA DEL PACIENTE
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
        % Verificar que contenga datos reales y no solo comas (ej: ",,,,,,,,,,,,")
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
    % Ignorar si reaparece un encabezado accidentalmente
    if ~isempty(strfind(lineas_validas{i}, 'HR')) && ~isempty(strfind(lineas_validas{i}, 'O2Sat'))
        continue;
    end

    % 'split' mediante regexp mantiene estrictamente las celdas vacías como ''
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

%% 3. CÁLCULO DE ESTADÍSTICOS (Orden estricto del entrenamiento)
estadisticos_mediciones = [];

for j = 1:13
    columna_actual = datos_temporales(:, j);
    valores_reales = columna_actual(~isnan(columna_actual));

    if isempty(valores_reales)
        % Si no hay registros en absoluto para esta métrica, se inicializa en 0
        v_mean = 0; v_std = 0; v_min = 0; v_max = 0;
    else
        v_mean = mean(valores_reales);
        v_std  = std(valores_reales);
        v_min  = min(valores_reales);
        v_max  = max(valores_reales);

        if isnan(v_std); v_std = 0; end % Corrección por si solo hay un registro
    end

    % Ajuste crucial: Bilirubin_total (columna 9) NO tiene 'std' en tu entrenamiento
    if j == 9
        estadisticos_mediciones = [estadisticos_mediciones, v_mean, v_min, v_max];
    else
        estadisticos_mediciones = [estadisticos_mediciones, v_mean, v_std, v_min, v_max];
    end
end

%% 4. ENSAMBLAR EL VECTOR DE CARACTERÍSTICAS (Exactamente 54 Columnas)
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
        % Imprimir Bilirrubina omitiendo el STD ausente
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

%% 6. CARGAR RED NEURONAL Y REDIMENSIONAR PARÁMETROS
if ~exist(archivo_red, 'file')
    error('El archivo de la red neuronal "%s" no existe.', archivo_red);
end

load(archivo_red); % Carga el struct 'red'

W1 = red.W1;
b1 = red.b1;
W2 = red.W2;
b2 = red.b2;
valMin = red.valMin;
valMax = red.valMax;
ymax = red.ymax;
ymin = red.ymin;

% Forzar vectores columna en los sesgos (bias)
if size(b1, 2) > 1; b1 = b1'; end
if size(b2, 2) > 1; b2 = b2'; end

%% 7. NORMALIZACIÓN IDÉNTICA AL ENTRENAMIENTO
rango = valMax - valMin;
rango(rango == 0) = 1; % Prevenir divisiones por cero

X_norm = ((ymax - ymin) * (X_paciente - valMin)) ./ rango + ymin;
X_norm(isnan(X_norm)) = ymin;

%% 8. ARQUITECTURA DE EVALUACIÓN (PROPAGACIÓN HACIA ADELANTE)
s_max = @(z) exp(z - max(z, [], 1)) / sum(exp(z - max(z, [], 1)), 1);

a1 = tanh(W1 * X_norm' + b1);
a2 = s_max(W2 * a1 + b2);

%% 9. DESPLIEGUE CLÍNICO Y PORCENTAJES
porcentaje_sepsis = a2(1) * 100;
porcentaje_sirs = a2(2) * 100;

fprintf('=====================================================================\n');
fprintf('                 DIAGNÓSTICO PREDICTIVO DE LA RED NEURONAL           \n');
fprintf('=====================================================================\n');
fprintf(' -> Distribución de Clasificación Probabilística:\n');
fprintf('    [+] Probabilidad de SEPSIS: %6.2f%%\n', porcentaje_sepsis);
fprintf('    [-] Probabilidad de SIRS:   %6.2f%%\n', porcentaje_sirs);
fprintf('---------------------------------------------------------------------\n');

if (a2(1) > a2(2))
    fprintf(' CLASIFICACIÓN FINAL: ==> [ SEPSIS ]\n');
    fprintf(' Estado: Cuidado Crítico. Los criterios de Sepsis superan a los de SIRS.\n');
else
    fprintf(' CLASIFICACIÓN FINAL: ==> [ SIRS ]\n');
    fprintf(' Estado: Síndrome de Respuesta Inflamatoria Sistémica detectado (No Sepsis).\n');
end
fprintf('=====================================================================\n\n');
