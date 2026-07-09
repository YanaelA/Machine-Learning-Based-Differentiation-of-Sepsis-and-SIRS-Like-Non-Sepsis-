clc; close all; clear all;

% Carga automática y silenciosa del paquete de estadísticas
if (exist('OCTAVE_VERSION', 'builtin') ~= 0)
    pkg load statistics;
end

%% 1. CONFIGURACIÓN DE ARCHIVOS
archivo_paciente = 'p000141.csv';
archivo_modelo = 'modelo_sepsis_binario.mat';

%% 2. LECTURA ROBUSTA DEL PACIENTE (PREVENCIÓN DE DESFASE DE COMAS)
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

%% 3. CÁLCULO DE ESTADÍSTICOS (Orden estricto coincidente con el entrenamiento)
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

    % Omitir el std exclusivo de Bilirubin_total (columna 9) como en el entrenamiento
    if j == 9
        estadisticos_mediciones = [estadisticos_mediciones, v_mean, v_min, v_max];
    else
        estadisticos_mediciones = [estadisticos_mediciones, v_mean, v_std, v_min, v_max];
    end
end

%% 4. ENSAMBLAR EL VECTOR DE CARACTERÍSTICAS (54 Columnas Exactas)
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

%% 6. CARGAR MODELO MAQUINA DE SOPORTE VECTORIAL (SVM)
if ~exist(archivo_modelo, 'file')
    error('El archivo del modelo SVM "%s" no existe.', archivo_modelo);
end

load(archivo_modelo); % Carga 'modelo_svm', 'mu', 'sigma'

%% 7. NORMALIZACIÓN MEDIANTE Z-SCORE (IDÉNTICA AL SCRIPT DE ENTRENAMIENTO)
X_norm = (X_paciente - mu) ./ sigma;
X_norm(isnan(X_norm)) = 0; % En Z-score, sustituir NaNs residuales por 0 (el centro de la población)

%% 8. INFERENCIA CLÍNICA MEDIANTE LIBSVM (svmpredict)
% Creamos una etiqueta ficticia (0) requerida por la sintaxis de svmpredict
etiqueta_dummy = 0;

try
    % El flag '-q' ejecuta la predicción en modo silencioso para mantener limpia la interfaz
    [clase_predicha, exactitud_dummy, valores_decision] = svmpredict(etiqueta_dummy, X_norm, modelo_svm, '-q');
catch
    error('Error al ejecutar svmpredict. Asegúrate de tener instalado y agregado el paquete LIBSVM en Octave.');
end

%% 9. DESPLIEGUE CLÍNICO DEL RESULTADO SVM
fprintf('=====================================================================\n');
fprintf('               DIAGNÓSTICO PREDICTIVO DEL MODELO SVM                 \n');
fprintf('=====================================================================\n');
fprintf(' CONFIGURACIÓN DEL KERNEL: RBF (Función de Base Radial) | C=100 | g=0.001\n');
fprintf('---------------------------------------------------------------------\n');

% Nota explicativa sobre los valores de decisión en SVM:
% En una clasificación binaria de LIBSVM, el signo del valor de decisión indica el lado
% del hiperplano en el que se ubica el vector normalizado del paciente.
fprintf(' -> Análisis Geométrico en el Hiperplano:\n');
fprintf('    [•] Valor de decisión del margen: %+.4f\n', valores_decision);
fprintf('---------------------------------------------------------------------\n');

if clase_predicha == 1
    fprintf(' CLASIFICACIÓN FINAL: ==> [ SEPSIS (Etiqueta 1) ]\n');
    fprintf(' Estado: Alerta de Cuidado Crítico. El perfil matemático del paciente se localiza\n');
    fprintf('         dentro de la región geométrica asignada a infecciones sistémicas.\n');
else
    fprintf(' CLASIFICACIÓN FINAL: ==> [ SIRS (Etiqueta 0) ]\n');
    fprintf(' Estado: Paciente Estable. El perfil molecular y de signos vitales correlaciona\n');
    fprintf('         con una respuesta inflamatoria de origen no infeccioso.\n');
end
fprintf('=====================================================================\n\n');
