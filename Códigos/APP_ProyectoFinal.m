function App_Diagnostico_Visual()
    clc; clear all; close all;


    if (exist('OCTAVE_VERSION', 'builtin') ~= 0)
        warning('off', 'all');
        try pkg load statistics; catch; end
    end

    % 1. Inicializar la estructura centralizada de datos
    datos_sistema.valores_ideales = [90, 98, 36.5, 120, 18, 0, 40, 7.4, 0.8, 0.9, 8.5, 250, 1.2]; % Referencias clínicas
    datos_sistema.var_clinicas = {'HR', 'O2Sat', 'Temp', 'SBP', 'Resp', 'BaseExcess', 'FiO2', ...
                                  'pH', 'Bilirubin_total', 'Creatinine', 'WBC', 'Platelets', 'Lactate'};
    datos_sistema.data_global = NaN(1, 13);
    datos_sistema.metadatos = struct('Nombre', '', 'Edad', NaN, 'Genero', NaN, 'HospTime', NaN);

    % 2. Mapeo de handles para evitar errores de Scope en Octave
    datos_sistema.fh.mostrar_principal = @mostrar_pantalla_principal;
    datos_sistema.fh.mostrar_nuevo = @mostrar_pantalla_nuevo_paciente;
    datos_sistema.fh.cargar_existente = @cargar_paciente_existente;
    datos_sistema.fh.validar_y_continuar = @validar_y_continuar;
    datos_sistema.fh.mostrar_gestor_horas = @mostrar_pantalla_gestor_horas;
    datos_sistema.fh.agregar_fila_hora = @agregar_fila_hora;
    datos_sistema.fh.eliminar_fila_hora = @eliminar_fila_hora;
    datos_sistema.fh.modificar_fila_hora = @modificar_fila_hora;
    datos_sistema.fh.procesar_guardado = @procesar_guardado;
    datos_sistema.fh.lanzar_motores_diagnostico = @lanzar_motores_diagnostico;
    datos_sistema.fh.actualizar_previsualizacion = @actualizar_previsualizacion;
    datos_sistema.fh.analizar_estabilidad_temporal = @analizar_estabilidad_temporal;
    datos_sistema.fh.cambiar_hora_navegacion = @cambiar_hora_navegacion;

    % 3. Ventana Principal (Dynamic Responsiveness Activo)
    h_fig = figure('Name', 'Clinical Sepsis Diagnostician App', ...
                   'NumberTitle', 'off', ...
                   'MenuBar', 'none', ...
                   'ToolBar', 'none', ...
                   'Position', [200, 100, 850, 550], ...
                   'DefaultUicontrolUnits', 'normalized', ...
                   'Color', [0.94, 0.96, 0.98]);

    set(h_fig, 'UserData', datos_sistema);
    mostrar_pantalla_principal(h_fig);
end

%% =========================================================================
%% PANTALLA 1: MENÚ PRINCIPAL
%% =========================================================================
function mostrar_pantalla_principal(h_fig, ~, ~)
    clf(h_fig);
    datos = get(h_fig, 'UserData');
    f_nuevo = datos.fh.mostrar_nuevo;
    f_cargar = datos.fh.cargar_existente;

    uicontrol(h_fig, 'Style', 'text', 'String', 'SISTEMA INTELIGENTE DE DIAGNÓSTICO DE SEPSIS', ...
              'Position', [0, 0.836, 1, 0.109], 'FontSize', 18, 'FontWeight', 'bold', ...
              'ForegroundColor', [1, 1, 1], 'BackgroundColor', [0.10, 0.32, 0.54]);

    uicontrol(h_fig, 'Style', 'text', 'String', 'Seleccione una ruta de trabajo clínico para iniciar:', ...
              'Position', [0.058, 0.709, 0.882, 0.054], 'FontSize', 12, 'FontAngle', 'italic', ...
              'BackgroundColor', [0.94, 0.96, 0.98]);

    uicontrol(h_fig, 'Style', 'pushbutton', 'String', '➕    AGREGAR NUEVO PACIENTE', ...
              'Position', [0.205, 0.436, 0.588, 0.118], 'FontSize', 13, 'FontWeight', 'bold', ...
              'BackgroundColor', [0.20, 0.60, 0.35], 'ForegroundColor', [1, 1, 1], ...
              'Callback', @(src, ev) f_nuevo(h_fig));

    uicontrol(h_fig, 'Style', 'pushbutton', 'String', '📂    VISUALIZAR / MODIFICAR PACIENTE EXISTENTE', ...
              'Position', [0.205, 0.254, 0.588, 0.118], 'FontSize', 13, 'FontWeight', 'bold', ...
              'BackgroundColor', [0.15, 0.45, 0.75], 'ForegroundColor', [1, 1, 1], ...
              'Callback', @(src, ev) f_cargar(h_fig));
end

%% =========================================================================
%% PANTALLA 2: FORMULARIO DEMOGRÁFICO
%% =========================================================================
function mostrar_pantalla_nuevo_paciente(h_fig, ~, ~)
    clf(h_fig);
    datos = get(h_fig, 'UserData');

    datos.data_global = [];
    datos.metadatos = struct('Nombre', '', 'Edad', NaN, 'Genero', NaN, 'HospTime', NaN);
    set(h_fig, 'UserData', datos);

    f_principal = datos.fh.mostrar_principal;
    f_validar = datos.fh.validar_y_continuar;

    uicontrol(h_fig, 'Style', 'text', 'String', 'REGISTRO DE EXPEDIENTE NUEVO', ...
              'Position', [0, 0.854, 1, 0.090], 'FontSize', 16, 'FontWeight', 'bold', ...
              'ForegroundColor', [1, 1, 1], 'BackgroundColor', [0.20, 0.60, 0.35]);

    uicontrol(h_fig, 'Style', 'text', 'String', 'Nombre del Paciente:', 'Position', [0.235, 0.672, 0.235, 0.045], 'FontSize', 11, 'HorizontalAlignment', 'right', 'BackgroundColor', [0.94, 0.96, 0.98]);
    h_nom = uicontrol(h_fig, 'Style', 'edit', 'String', '', 'Position', [0.494, 0.672, 0.270, 0.054], 'FontSize', 11, 'BackgroundColor', [1,1,1]);

    uicontrol(h_fig, 'Style', 'text', 'String', 'Edad (Años):', 'Position', [0.235, 0.563, 0.235, 0.045], 'FontSize', 11, 'HorizontalAlignment', 'right', 'BackgroundColor', [0.94, 0.96, 0.98]);
    h_edad = uicontrol(h_fig, 'Style', 'edit', 'String', '', 'Position', [0.494, 0.563, 0.270, 0.054], 'FontSize', 11, 'BackgroundColor', [1,1,1]);

    uicontrol(h_fig, 'Style', 'text', 'String', 'Género (1=Masc, 0=Fem):', 'Position', [0.235, 0.454, 0.235, 0.045], 'FontSize', 11, 'HorizontalAlignment', 'right', 'BackgroundColor', [0.94, 0.96, 0.98]);
    h_gen = uicontrol(h_fig, 'Style', 'edit', 'String', '', 'Position', [0.494, 0.454, 0.270, 0.054], 'FontSize', 11, 'BackgroundColor', [1,1,1]);

    uicontrol(h_fig, 'Style', 'text', 'String', 'Tiempo Ingreso UCI (HospAdmTime):', 'Position', [0.176, 0.345, 0.294, 0.045], 'FontSize', 11, 'HorizontalAlignment', 'right', 'BackgroundColor', [0.94, 0.96, 0.98]);
    h_hosp = uicontrol(h_fig, 'Style', 'edit', 'String', '', 'Position', [0.494, 0.345, 0.270, 0.054], 'FontSize', 11, 'BackgroundColor', [1,1,1]);

    uicontrol(h_fig, 'Style', 'pushbutton', 'String', '◀    Atrás', 'Position', [0.235, 0.127, 0.188, 0.081], 'FontSize', 11, ...
              'BackgroundColor', [0.5, 0.5, 0.5], 'ForegroundColor', [1,1,1], ...
              'Callback', @(src, ev) f_principal(h_fig));

    uicontrol(h_fig, 'Style', 'pushbutton', 'String', 'Siguiente    ▶', 'Position', [0.576, 0.127, 0.188, 0.081], 'FontSize', 11, ...
              'BackgroundColor', [0.10, 0.32, 0.54], 'ForegroundColor', [1,1,1], ...
              'Callback', @(src, ev) f_validar(h_fig, h_nom, h_edad, h_gen, h_hosp));
end

function validar_y_continuar(h_fig, h_nom, h_edad, h_gen, h_hosp)
    datos = get(h_fig, 'UserData');
    datos.metadatos.Nombre = strtrim(get(h_nom, 'String'));
    datos.metadatos.Edad = str2double(get(h_edad, 'String'));
    datos.metadatos.Genero = str2double(get(h_gen, 'String'));
    datos.metadatos.HospTime = str2double(get(h_hosp, 'String'));

    if isempty(datos.metadatos.Nombre) || isnan(datos.metadatos.Edad) || isnan(datos.metadatos.Genero) || isnan(datos.metadatos.HospTime)
        msgbox('Por favor rellene todos los campos con valores numéricos válidos antes de avanzar.', 'Campos Vacíos', 'warn');
    else
        valores_previos = cell(1, 13);
        for v = 1:13; valores_previos{v} = ''; end

        inputs = inputdlg(datos.var_clinicas, 'Captura Inicial: Signos Vitales - Hora 1', 1, valores_previos);
        if ~isempty(inputs)
            fila_nueva = NaN(1, 13);
            for v = 1:13
                val_txt = strtrim(inputs{v});
                if ~isempty(val_txt) && ~strcmpi(val_txt, 'NaN')
                    fila_nueva(v) = str2double(val_txt);
                end
            end
            datos.data_global = fila_nueva;
            set(h_fig, 'UserData', datos);

            f_gestor = datos.fh.mostrar_gestor_horas;
            f_gestor(h_fig, false);
        end
    end
end

%% =========================================================================
%% PANTALLA 3: GESTOR DE REGISTRO TEMPORAL
%% =========================================================================
function mostrar_pantalla_gestor_horas(h_fig, modo_edicion)
    clf(h_fig);
    datos = get(h_fig, 'UserData');

    f_agregar = datos.fh.agregar_fila_hora;
    f_modificar = datos.fh.modificar_fila_hora;
    f_eliminar = datos.fh.eliminar_fila_hora;
    f_diagnostico = datos.fh.lanzar_motores_diagnostico;
    f_principal = datos.fh.mostrar_principal;
    f_guardar = datos.fh.procesar_guardado;
    f_nuevo = datos.fh.mostrar_nuevo;
    f_preview = datos.fh.actualizar_previsualizacion;
    f_analisis_temporal = datos.fh.analizar_estabilidad_temporal;
    f_navegar = datos.fh.cambiar_hora_navegacion;

    [~, nombre_limpio, extension_limpia] = fileparts(datos.metadatos.Nombre);
    if isempty(nombre_limpio)
        texto_nombre = datos.metadatos.Nombre;
    else
        texto_nombre = [nombre_limpio, extension_limpia];
    end

    if modo_edicion
        color_banner = [0.15, 0.45, 0.75];
        texto_banner = ['EXPEDIENTE: ', texto_nombre];
    else
        color_banner = [0.20, 0.60, 0.35];
        texto_banner = ['GESTIÓN TEMPORAL DE SIGNOS VITALES - ', texto_nombre];
    end

    uicontrol(h_fig, 'Style', 'text', 'String', texto_banner, ...
              'Position', [0, 0.900, 1, 0.081], 'FontSize', 14, 'FontWeight', 'bold', ...
              'ForegroundColor', [1, 1, 1], 'BackgroundColor', color_banner);

    uicontrol(h_fig, 'Style', 'text', 'String', 'HISTORIAL DE HORAS', 'Position', [0.035, 0.827, 0.305, 0.045], ...
              'FontSize', 11, 'FontWeight', 'bold', 'HorizontalAlignment', 'left', 'BackgroundColor', [0.94, 0.96, 0.98]);

    lista_strings = {};
    for h = 1:size(datos.data_global, 1)
        lista_strings{end+1} = sprintf('    ⏱️    Registro Clínico [ Hora %02d ]', h);
    end

    uicontrol(h_fig, 'Style', 'text', 'String', '🔎 PREVISUALIZACIÓN DE VALORES', 'Position', [0.370, 0.827, 0.340, 0.045], ...
              'FontSize', 11, 'FontWeight', 'bold', 'HorizontalAlignment', 'left', 'BackgroundColor', [0.94, 0.96, 0.98]);

    h_preview_box = uicontrol(h_fig, 'Style', 'edit', 'Max', 2, 'Min', 0, 'HorizontalAlignment', 'left', ...
                              'Position', [0.370, 0.372, 0.340, 0.436], 'FontSize', 10, 'BackgroundColor', [1, 1, 1], 'Enable', 'inactive');

    h_listbox = uicontrol(h_fig, 'Style', 'listbox', 'String', lista_strings, 'Position', [0.035, 0.290, 0.305, 0.518], ...
                          'FontSize', 11, 'Value', 1, 'Callback', @(src, ev) f_preview(h_fig, src, h_preview_box));

    h_btn_ant = uicontrol(h_fig, 'Style', 'pushbutton', 'String', '◀  Hora Anterior', ...
                          'Position', [0.370, 0.290, 0.165, 0.063], 'FontSize', 10, 'FontWeight', 'bold', ...
                          'Callback', @(src, ev) f_navegar(h_fig, h_listbox, h_preview_box, -1));

    h_btn_sig = uicontrol(h_fig, 'Style', 'pushbutton', 'String', 'Hora Siguiente  ▶', ...
                          'Position', [0.545, 0.290, 0.165, 0.063], 'FontSize', 10, 'FontWeight', 'bold', ...
                          'Callback', @(src, ev) f_navegar(h_fig, h_listbox, h_preview_box, 1));

    uicontrol(h_fig, 'Style', 'text', 'String', '📊 RESUMEN CLÍNICO', 'Position', [0.735, 0.827, 0.235, 0.045], ...
              'FontSize', 11, 'FontWeight', 'bold', 'BackgroundColor', [0.94, 0.96, 0.98]);

    total_celdas = numel(datos.data_global);
    celdas_rellenas = sum(~isnan(datos.data_global(:)));
    porcentaje = (celdas_rellenas / total_celdas) * 100;

    string_resumen = {
        '';
        sprintf(' Total Horas: %d', size(datos.data_global, 1));
        '';
        sprintf(' Métricas Totales:\n %d de %d', celdas_rellenas, total_celdas);
        '';
        sprintf(' Densidad de Datos:\n %.1f%%', porcentaje);
    };
    uicontrol(h_fig, 'Style', 'text', 'String', string_resumen, 'Position', [0.735, 0.527, 0.235, 0.281], ...
              'FontSize', 11, 'BackgroundColor', [0.90, 0.93, 0.96], 'FontWeight', 'bold', 'ForegroundColor', [0.10, 0.32, 0.54]);

    uicontrol(h_fig, 'Style', 'pushbutton', 'String', '➕    Agregar Hora', ...
              'Position', [0.035, 0.190, 0.150, 0.069], 'FontSize', 10, 'FontWeight', 'bold', 'BackgroundColor', [0.90, 0.93, 0.96], ...
              'Callback', @(src, ev) f_agregar(h_fig, h_listbox, modo_edicion));

    uicontrol(h_fig, 'Style', 'pushbutton', 'String', '📝    Modificar', ...
              'Position', [0.194, 0.190, 0.147, 0.069], 'FontSize', 10, 'FontWeight', 'bold', 'BackgroundColor', [0.90, 0.93, 0.96], ...
              'Callback', @(src, ev) f_modificar(h_fig, h_listbox, modo_edicion));

    uicontrol(h_fig, 'Style', 'pushbutton', 'String', '❌    Eliminar Hora', ...
              'Position', [0.370, 0.190, 0.158, 0.069], 'FontSize', 10, 'FontWeight', 'bold', 'BackgroundColor', [0.95, 0.88, 0.88], ...
              'Callback', @(src, ev) f_eliminar(h_fig, h_listbox, modo_edicion));

    if modo_edicion
        uicontrol(h_fig, 'Style', 'pushbutton', 'String', '🩺EJECUTAR DIAGNÓSTICO', ...
                  'Position', [0.735, 0.400, 0.235, 0.090], 'FontSize', 10, 'FontWeight', 'bold', ...
                  'BackgroundColor', [0.67, 0.23, 0.23], 'ForegroundColor', [1, 1, 1], ...
                  'Callback', @(src, ev) f_diagnostico(h_fig));

        uicontrol(h_fig, 'Style', 'pushbutton', 'String', '📈 EVOLUCIÓN TEMPORAL', ...
                  'Position', [0.735, 0.290, 0.235, 0.090], 'FontSize', 10, 'FontWeight', 'bold', ...
                  'BackgroundColor', [0.10, 0.32, 0.54], 'ForegroundColor', [1, 1, 1], ...
                  'Callback', @(src, ev) f_analisis_temporal(h_fig));
    end

    if modo_edicion
        uicontrol(h_fig, 'Style', 'pushbutton', 'String', '◀    Volver al Menú', 'Position', [0.035, 0.063, 0.188, 0.072], 'FontSize', 11, ...
                  'Callback', @(src, ev) f_principal(h_fig));
        uicontrol(h_fig, 'Style', 'pushbutton', 'String', '💾    Guardar Cambios', 'Position', [0.247, 0.063, 0.188, 0.072], 'FontSize', 11, ...
                  'BackgroundColor', [0.15, 0.45, 0.75], 'ForegroundColor', [1,1,1], ...
                  'Callback', @(src, ev) f_guardar(h_fig, true));
    else
        uicontrol(h_fig, 'Style', 'pushbutton', 'String', '◀    Datos Demog.', 'Position', [0.035, 0.063, 0.188, 0.072], 'FontSize', 11, ...
                  'Callback', @(src, ev) f_nuevo(h_fig));
        uicontrol(h_fig, 'Style', 'pushbutton', 'String', '💾    Generar CSV', 'Position', [0.247, 0.063, 0.188, 0.072], 'FontSize', 11, ...
                  'BackgroundColor', [0.20, 0.60, 0.35], 'ForegroundColor', [1,1,1], ...
                  'Callback', @(src, ev) f_guardar(h_fig, false));
    end

    datos.h_btn_ant = h_btn_ant;
    datos.h_btn_sig = h_btn_sig;
    set(h_fig, 'UserData', datos);

    datos.fh.actualizar_previsualizacion(h_fig, h_listbox, h_preview_box);
end

%% =========================================================================
%% FUNCIÓN DE NAVEGACIÓN SUCESIVA ENTRE REGISTROS
%% =========================================================================
function cambiar_hora_navegacion(h_fig, h_listbox, h_preview_box, direccion)
    datos = get(h_fig, 'UserData');
    idx_actual = get(h_listbox, 'Value');
    total_horas = size(datos.data_global, 1);
    nuevo_idx = idx_actual + direccion;

    if nuevo_idx >= 1 && nuevo_idx <= total_horas
        set(h_listbox, 'Value', nuevo_idx);
        datos.fh.actualizar_previsualizacion(h_fig, h_listbox, h_preview_box);
    end
end

%% =========================================================================
%% FUNCION DE PREVISUALIZACION DINÁMICA
%% =========================================================================
function actualizar_previsualizacion(h_fig, h_listbox, h_preview_box)
    datos = get(h_fig, 'UserData');
    idx = get(h_listbox, 'Value');
    total_horas = size(datos.data_global, 1);

    if isempty(idx) || idx < 1 || idx > total_horas
        set(h_preview_box, 'String', 'Seleccione una hora para ver sus registros.');
        return;
    end

    if isfield(datos, 'h_btn_ant') && ishandle(datos.h_btn_ant)
        set(datos.h_btn_ant, 'Enable', 'on');
    end
    if isfield(datos, 'h_btn_sig') && ishandle(datos.h_btn_sig)
        set(datos.h_btn_sig, 'Enable', 'on');
    end

    contenido_texto = {};
    contenido_texto{end+1} = sprintf(' --- REGISTROS DE LA HORA %02d ---', idx);
    contenido_texto{end+1} = '';

    for v = 1:13
        valor = datos.data_global(idx, v);
        if isnan(valor)
            txt_val = '[ VACÍO ]';
        else
            txt_val = num2str(valor);
        end
        contenido_texto{end+1} = sprintf('    • %-16s : %s', datos.var_clinicas{v}, txt_val);
    end

    set(h_preview_box, 'String', contenido_texto);
end

%% =========================================================================
%% OPERACIONES DE DATOS TEMPORALES
%% =========================================================================
function agregar_fila_hora(h_fig, h_listbox, modo_edicion)
    datos = get(h_fig, 'UserData');
    valores_previos = cell(1, 13);
    for v = 1:13; valores_previos{v} = ''; end

    idx_nueva = size(datos.data_global, 1) + 1;
    inputs = inputdlg(datos.var_clinicas, [sprintf('Ingresar Signos Vitales - Hora %d', idx_nueva)], 1, valores_previos);

    if ~isempty(inputs)
        fila_nueva = NaN(1, 13);
        for v = 1:13
            val_txt = strtrim(inputs{v});
            if ~isempty(val_txt) && ~strcmpi(val_txt, 'NaN')
                fila_nueva(v) = str2double(val_txt);
            end
        end
        datos.data_global = [datos.data_global; fila_nueva];
        set(h_fig, 'UserData', datos);

        f_gestor = datos.fh.mostrar_gestor_horas;
        f_gestor(h_fig, modo_edicion);
    end
end

function eliminar_fila_hora(h_fig, h_listbox, modo_edicion)
    datos = get(h_fig, 'UserData');
    idx = get(h_listbox, 'Value');
    if size(datos.data_global, 1) > 1
        datos.data_global(idx, :) = [];
        set(h_fig, 'UserData', datos);
        f_gestor = datos.fh.mostrar_gestor_horas;
        f_gestor(h_fig, modo_edicion);
    else
        msgbox('El sistema clínico requiere conservar al menos 1 hora de historial.', 'Operación Denegada', 'warn');
    end
end

function modificar_fila_hora(h_fig, h_listbox, modo_edicion)
    datos = get(h_fig, 'UserData');
    idx = get(h_listbox, 'Value');

    valores_previos = cell(1, 13);
    for v = 1:13
        if isnan(datos.data_global(idx, v)); valores_previos{v} = '';
        else; valores_previos{v} = num2str(datos.data_global(idx, v)); end
    end

    inputs = inputdlg(datos.var_clinicas, [sprintf('Modificar Signos Vitales - Hora %d', idx)], 1, valores_previos);
    if ~isempty(inputs)
        for v = 1:13
            val_txt = strtrim(inputs{v});
            if isempty(val_txt) || strcmpi(val_txt, 'NaN'); datos.data_global(idx, v) = NaN;
            else; datos.data_global(idx, v) = str2double(val_txt); end
        end
        set(h_fig, 'UserData', datos);
        f_gestor = datos.fh.mostrar_gestor_horas;
        f_gestor(h_fig, modo_edicion);
    end
end

%% =========================================================================
%% FORMATO DE ESCRITURA AJUSTADO AL DOCUMENTO EXCEL
%% =========================================================================
function procesar_guardado(h_fig, es_sobreescritura)
    datos = get(h_fig, 'UserData');
    if es_sobreescritura
        nombre_final = datos.metadatos.Nombre;
    else
        nombre_final = [datos.metadatos.Nombre, '.csv'];
    end

    fid = fopen(nombre_final, 'w');
    if fid == -1; error('No se pudo escribir el archivo .csv'); end

    fprintf(fid, 'Age,Gender,HospAdmTime\n');
    fprintf(fid, '%.2f,%d,%.2f\n', datos.metadatos.Edad, datos.metadatos.Genero, datos.metadatos.HospTime);
    fprintf(fid, '\n');

    for v = 1:12; fprintf(fid, '%s,', datos.var_clinicas{v}); end
    fprintf(fid, '%s\n', datos.var_clinicas{13});
    fprintf(fid, '\n');

    for h = 1:size(datos.data_global, 1)
        for v = 1:13
            if isnan(datos.data_global(h, v))
                fprintf(fid, '');
            else
                fprintf(fid, '%s', num2str(datos.data_global(h, v)));
            end
            if v < 13; fprintf(fid, ','); end
        end
        fprintf(fid, '\n');
    end
    fclose(fid);

    msgbox(['¡Archivo "', nombre_final, '" guardado con éxito!'], 'Guardado Exitoso', 'help');
    f_principal = datos.fh.mostrar_principal;
    f_principal(h_fig);
end

%% =========================================================================
%% CARGAR PACIENTE: PROTECCIÓN
%% =========================================================================
function cargar_paciente_existente(h_fig, ~, ~)
    [archivo, ruta] = uigetfile('*.csv', 'Seleccionar Archivo Clínico .csv');
    if archivo ~= 0
        archivo_completo = fullfile(ruta, archivo);
        contenido = fileread(archivo_completo);
        lineas = strsplit(contenido, {'\n', '\r'});

        lineas_validas = {};
        for i = 1:length(lineas)
            t = strtrim(lineas{i});
            if ~isempty(t)
                if ~isempty(strtrim(strrep(t, ',', ''))); lineas_validas{end+1} = t; end
            end
        end

        if isempty(lineas_validas)
            msgbox('Error: El archivo está vacío.', 'Archivo Inválido', 'error');
            return;
        end

        primera_linea = lineas_validas{1};
        if ~isempty(strfind(primera_linea, 'SepsisLabel')) || ~isempty(strfind(primera_linea, 'HR_mean'))
            msgbox('Error: El archivo seleccionado no corresponde al formato de diagnóstico clínico de un paciente.', ...
                   'Formato Inadecuado', 'error');
            return;
        end

        idx_variables = 0;
        for i = 1:length(lineas_validas)
            elementos_cabecera = regexp(lineas_validas{i}, ',', 'split');
            if length(elementos_cabecera) >= 13 && strcmp(strtrim(elementos_cabecera{1}), 'HR') && strcmp(strtrim(elementos_cabecera{2}), 'O2Sat')
                idx_variables = i;
                break;
            end
        end

        if idx_variables == 0 || length(lineas_validas) < 2
            msgbox('Error: El archivo seleccionado no corresponde al formato de diagnóstico clínico de un paciente.', ...
                   'Formato Inadecuado', 'error');
            return;
        end

        datos = get(h_fig, 'UserData');
        metadatos_valores = regexp(lineas_validas{2}, ',', 'split');

        if length(metadatos_valores) < 3 || isnan(str2double(metadatos_valores{1}))
            msgbox('Error: Estructura demográfica del paciente corrupta o inválida.', 'Error de Lectura', 'error');
            return;
        end

        datos.metadatos.Nombre = archivo_completo;
        datos.metadatos.Edad = str2double(metadatos_valores{1});
        datos.metadatos.Genero = str2double(metadatos_valores{2});
        datos.metadatos.HospTime = str2double(metadatos_valores{3});

        datos.data_global = [];
        for i = (idx_variables + 1):length(lineas_validas)
            fila_celdas = regexp(lineas_validas{i}, ',', 'split');
            if length(fila_celdas) >= 13
                fila_num = NaN(1, 13);
                for j = 1:13
                    val_str = strtrim(fila_celdas{j});
                    if ~isempty(val_str); fila_num(j) = str2double(val_str); end
                end
                datos.data_global = [datos.data_global; fila_num];
            end
        end

        set(h_fig, 'UserData', datos);
        f_gestor = datos.fh.mostrar_gestor_horas;
        f_gestor(h_fig, true);
    end
end

%% =========================================================================
%% MOTOR DE INFERENCIA IA: DETECCIÓN DE TEXTO Y BLOQUEO POR CANCELACIÓN/X
%% =========================================================================
function lanzar_motores_diagnostico(h_fig)
    datos = get(h_fig, 'UserData');
    data_trabajo = datos.data_global;


    for j = 1:13
        columna_actual = data_trabajo(:, j);
        valores_reales = columna_actual(~isnan(columna_actual));

        if isempty(valores_reales)
            nombre_v = datos.var_clinicas{j};
            ideal_v = datos.valores_ideales(j);

            opciones = {
                '1. Continuar sin este dato';
                ['2. Usar Valor Clínico de Referencia (', num2str(ideal_v), ')'];
                '3. AGREGAR VALOR MANUAL (Este dato no se agregara al expediente)'
            };

            [idx, ok] = listdlg('PromptString', sprintf('Falta métrica para [%s]. Elija una acción:', nombre_v), ...
                                'SelectionMode', 'single', ...
                                'ListString', opciones, ...
                                'Name', 'Gestor de Imputación Inteligente', ...
                                'ListSize', [350, 100]);

            if ~ok
                msgbox('Diagnóstico cancelado por el operador clínico.', 'Operación Cancelada', 'help');
                return;
            end

            if idx == 1
                data_trabajo(:, j) = 0;
            elseif idx == 2
                data_trabajo(:, j) = ideal_v;
            elseif idx == 3
                resp = inputdlg({[sprintf('Ingrese el valor clínico manual para %s:\n\n', nombre_v), '⚠️ (Recuerde que el valor introducido no se guarda en el expediente del paciente, solo se utilizará en el diagnóstico)']}, 'Valor Manual', 1, {''});
                if ~isempty(resp) && ~isempty(strtrim(resp{1}))
                    val_num = str2double(resp{1});
                    if ~isnan(val_num)
                        data_trabajo(:, j) = val_num;
                    else
                        msgbox('Error: El valor introducido no es un número válido. Operación cancelada.', 'Dato Inválido', 'error');
                        return;
                    end
                else
                    msgbox('Operación manual cancelada.', 'Operación Cancelada', 'help');
                    return;
                end
            end
        end
    end

    % Extracción automatizada de estadísticas
    v_mean = zeros(1, 13); v_std = zeros(1, 13); v_min = zeros(1, 13); v_max = zeros(1, 13);
    estadisticos_mediciones = [];

    for j = 1:13
        columna_actual = data_trabajo(:, j);
        valores_reales = columna_actual(~isnan(columna_actual));
        if isempty(valores_reales)
            v_mean(j) = 0; v_std(j) = 0; v_min(j) = 0; v_max(j) = 0;
        else
            v_mean(j) = mean(valores_reales);
            v_min(j) = min(valores_reales);
            v_max(j) = max(valores_reales);
            if length(valores_reales) > 1
                v_std(j) = std(valores_reales);
            else
                v_std(j) = 0;
            end
        end

        if j == 9
            estadisticos_mediciones = [estadisticos_mediciones, v_mean(j), v_min(j), v_max(j)];
        else
            estadisticos_mediciones = [estadisticos_mediciones, v_mean(j), v_std(j), v_min(j), v_max(j)];
        end
    end
    X_paciente = [datos.metadatos.Edad, datos.metadatos.Genero, datos.metadatos.HospTime, estadisticos_mediciones];
    X_paciente(isnan(X_paciente)) = 0;

    votos_sepsis = 0;
    votos_sirs = 0;

    % 1. PREDICCIÓN: RED NEURONAL
    str_red = 'No disponible (Falta archivo red_uwu.mat)';
    if exist('red_uwu.mat', 'file')
        load('red_uwu.mat');
        if size(red.b1, 2) > 1; red.b1 = red.b1'; end
        if size(red.b2, 2) > 1; red.b2 = red.b2'; end
        rango = red.valMax - red.valMin; rango(rango == 0) = 1;
        X_norm = ((red.ymax - red.ymin) * (X_paciente - red.valMin)) ./ rango + red.ymin;
        X_norm(isnan(X_norm)) = red.ymin;
        s_max = @(z) exp(z - max(z, [], 1)) / sum(exp(z - max(z, [], 1)), 1);
        a1 = tanh(red.W1 * X_norm' + red.b1);
        a2 = s_max(red.W2 * a1 + red.b2);

        prob_sep = a2(1) * 100;
        prob_sir = a2(2) * 100;
        if prob_sep >= 50
            diag_red = 'SEPSIS'; votos_sepsis = votos_sepsis + 0.2744;
        else
            diag_red = 'SIRS'; votos_sirs = votos_sirs + 0.2744;
        end
        str_red = sprintf('Umbral: 50%%   -   Sepsis: %.1f%%  |  SIRS: %.1f%%   -->   %s', prob_sep, prob_sir, diag_red);
    end

    % 2. PREDICCIÓN: KNN
    str_knn = 'No disponible (Falta archivo modelo_knn_campeon.mat)';
    if exist('modelo_knn_campeon.mat', 'file')
        load('modelo_knn_campeon.mat');
        X_norm_knn = (X_paciente - mu) ./ sigma; X_norm_knn(isnan(X_norm_knn)) = 0;
        distancias = sum(abs(X_train_norm - X_norm_knn), 2);
        [dists, idx] = sort(distancias);
        dists_k = dists(1:31); idx_k = idx(1:31);
        pesos = 1 ./ (dists_k + 1e-5); etiquetas_vecinos = y_train(idx_k);
        fuerza_total = sum(pesos);
        fuerza_sepsis = sum(pesos(etiquetas_vecinos == 2));

        prob_sep = (fuerza_sepsis/fuerza_total)*100;
        prob_sir = 100 - prob_sep;
        if prob_sep >= 39
            diag_knn = 'SEPSIS'; votos_sepsis = votos_sepsis + 0.2530;
        else
            diag_knn = 'SIRS'; votos_sirs = votos_sirs + 0.2530;
        end
        str_knn = sprintf('Umbral: 39%%   -   Sepsis: %.1f%%  |  SIRS: %.1f%%   -->   %s', prob_sep, prob_sir, diag_knn);
    end

    % 3. PREDICCIÓN: MOTOR BAYESIANO (KDE)
    str_bayes = 'No disponible (Falta archivo modelo_bayesiano.mat)';
    if exist('modelo_bayesiano.mat', 'file') == 2
        load('modelo_bayesiano.mat', 'med_global', 'mad_global', 'X_sep_norm', 'X_sirs_norm', ...
                                     'h_sep', 'h_sirs', 'p_sep', 'p_sirs', ...
                                     'columnas_clave', 'cols_to_log', 'umbral_optimo');

        X_pac_bayes = X_paciente(:, columnas_clave);
        for j_b = 1:size(X_pac_bayes, 2)
            if isnan(X_pac_bayes(j_b)) || X_pac_bayes(j_b) == 0
                X_pac_bayes(j_b) = med_global(j_b);
            end
        end
        X_pac_bayes(:, cols_to_log) = log(max(X_pac_bayes(:, cols_to_log), 0) + 1);
        X_pac_norm_bayes = max(min((X_pac_bayes - med_global) ./ mad_global, 3), -3);

        log_ps = 0; log_pi = 0;
        for j_b = 1:size(X_sep_norm, 2)
            u = (X_sep_norm(:, j_b) - X_pac_norm_bayes(j_b)) / h_sep(j_b);
            ker = exp(-0.5 * u.^2) ./ (sqrt(2 * pi) * h_sep(j_b));
            log_ps = log_ps + log(mean(ker) + 1e-8);
        end
        log_ps = log_ps + log(p_sep);

        for j_b = 1:size(X_sirs_norm, 2)
            u = (X_sirs_norm(:, j_b) - X_pac_norm_bayes(j_b)) / h_sirs(j_b);
            ker = exp(-0.5 * u.^2) ./ (sqrt(2 * pi) * h_sirs(j_b));
            log_pi = log_pi + log(mean(ker) + 1e-8);
        end
        log_pi = log_pi + log(p_sirs);

        max_log = max(log_ps, log_pi);
        prob_sepsis_b = exp(log_ps - max_log) / (exp(log_ps - max_log) + exp(log_pi - max_log));

        prob_sep = prob_sepsis_b * 100;
        prob_sir = (1 - prob_sepsis_b) * 100;
        if prob_sepsis_b >= umbral_optimo
            diag_bayes = 'SEPSIS'; votos_sepsis = votos_sepsis + 0.2133;
        else
            diag_bayes = 'SIRS'; votos_sirs = votos_sirs + 0.2133;
        end
        str_bayes = sprintf('Umbral: %.1f%%   -   Sepsis: %.1f%%  |  SIRS: %.1f%%   -->   %s', umbral_optimo*100, prob_sep, prob_sir, diag_bayes);
    end

    % 4. PREDICCIÓN: SVM INTEGRADO
    str_svm = 'No disponible (Falta modelo o caja de herramientas LIBSVM)';
    if exist('modelo_sepsis_binario.mat', 'file') && exist('svmpredict', 'file')
        load('modelo_sepsis_binario.mat');
        X_norm_svm = (X_paciente - mu) ./ sigma;
        X_norm_svm(isnan(X_norm_svm)) = 0;
        X_mat_calc = [X_norm_svm; X_norm_svm];
        Y_mat = [0; 0];
        [preds_calc, ~, valores_decision] = svmpredict(Y_mat, X_mat_calc, modelo_svm, '-q');
        prediccion_sepsis = preds_calc(1);
        margen_final = valores_decision(1);

        if prediccion_sepsis == 1
            diag_svm = 'SEPSIS'; votos_sepsis = votos_sepsis + 0.2590;
        else
            diag_svm = 'SIRS'; votos_sirs = votos_sirs + 0.2590;
        end
        str_svm = sprintf('Margen: %+.3f   -->   %s', margen_final, diag_svm);
    end

    % =========================================================================
    % RESOLUCIÓN DEL BAGGING CON EVALUACIÓN DE CRITERIOS METABÓLICOS DE SIRS
    % =========================================================================
    texto_secundario_sirs = '';

    if votos_sepsis > votos_sirs
        diagnostico_final = 'SEPSIS';
        color_final = [0.85, 0.00, 0.00];

    elseif votos_sepsis == votos_sirs
        diagnostico_final = 'ESTA EQULIBRADO (PRECAUCIÓN POSIBLE SEPSIS)';
        color_final = [0.95, 0.50, 0.00];
    else

        puntos_sirs = 0;
        detalles_sirs = {};

        if v_mean(1) > 90
            puntos_sirs = puntos_sirs + 1; detalles_sirs{end+1} = 'HR > 90';
        end
        if v_mean(3) > 38 || v_mean(3) < 36
            puntos_sirs = puntos_sirs + 1; detalles_sirs{end+1} = 'Temp fuera de rango';
        end
        if v_mean(5) > 20
            puntos_sirs = puntos_sirs + 1; detalles_sirs{end+1} = 'Resp > 20';
        end
        if v_mean(11) > 12 || v_mean(11) < 4
            puntos_sirs = puntos_sirs + 1; detalles_sirs{end+1} = 'WBC fuera de rango';
        end

        if puntos_sirs >= 2
            diagnostico_final = 'SIRS DETECTADO';
            color_final = [0.95, 0.50, 0.00];


            cadena_caract = strjoin(detalles_sirs, ', ');
            texto_secundario_sirs = sprintf('[Cumple %d/4 Criterios del SOFA: %s]', puntos_sirs, cadena_caract);
        else
            diagnostico_final = 'SIRS DETECTADO';
            color_final = [0.00, 0.60, 0.20];
            texto_secundario_sirs = sprintf('[Solo cumple con %d/4 Criterios del SOFA: %s]', puntos_sirs, cadena_caract);

        end
    end

    % =========================================================================
    % CONSTRUCCIÓN DE INTERFAZ
    % =========================================================================


    bg_azul_claro = [0.91, 0.94, 0.98];
    blue_border   = [0.20, 0.45, 0.75];
    blue_title    = [0.05, 0.20, 0.45];

    h_dialog = figure('Name', ' Reporte Clínico Multimodelo (IA)', ...
                      'NumberTitle', 'off', ...
                      'MenuBar', 'none', 'ToolBar', 'none', ...
                      'Position', [300, 100, 740, 640], ...
                      'Color', bg_azul_claro);


    uicontrol(h_dialog, 'Style', 'text', 'String', 'MÓDULO DE ADQUISICIÓN Y EVALUACIÓN PREDICTIVA MULTIMODELO', ...
              'Position', [20, 595, 700, 30], 'FontSize', 12, 'FontWeight', 'bold', ...
              'ForegroundColor', blue_title, 'HorizontalAlignment', 'center', 'BackgroundColor', bg_azul_claro);


    p1 = uipanel(h_dialog, 'Title', ' Red Neuronal Artificial', 'FontSize', 10, 'FontWeight', 'bold', ...
                 'ForegroundColor', blue_title, 'BackgroundColor', bg_azul_claro, ...
                 'HighlightColor', blue_border, 'ShadowColor', bg_azul_claro, ...
                 'Position', [0.04, 0.78, 0.92, 0.13]); % Proporciones relativas [X, Y, Ancho, Alto]
    uicontrol(p1, 'Style', 'text', 'String', str_red, ...
              'Units', 'normalized', 'Position', [0.02, 0.15, 0.96, 0.6], 'FontSize', 10, ...
              'HorizontalAlignment', 'left', 'BackgroundColor', bg_azul_claro, 'ForegroundColor', [0.25, 0.25, 0.25]);

    p2 = uipanel(h_dialog, 'Title', ' K-Nearest Neighbors (KNN)', 'FontSize', 10, 'FontWeight', 'bold', ...
                 'ForegroundColor', blue_title, 'BackgroundColor', bg_azul_claro, ...
                 'HighlightColor', blue_border, 'ShadowColor', bg_azul_claro, ...
                 'Position', [0.04, 0.63, 0.92, 0.13]);
    uicontrol(p2, 'Style', 'text', 'String', str_knn, ...
              'Units', 'normalized', 'Position', [0.02, 0.15, 0.96, 0.6], 'FontSize', 10, ...
              'HorizontalAlignment', 'left', 'BackgroundColor', bg_azul_claro, 'ForegroundColor', [0.25, 0.25, 0.25]);


    p3 = uipanel(h_dialog, 'Title', ' Motor Bayesiano (KDE)', 'FontSize', 10, 'FontWeight', 'bold', ...
                 'ForegroundColor', blue_title, 'BackgroundColor', bg_azul_claro, ...
                 'HighlightColor', blue_border, 'ShadowColor', bg_azul_claro, ...
                 'Position', [0.04, 0.48, 0.92, 0.13]);
    uicontrol(p3, 'Style', 'text', 'String', str_bayes, ...
              'Units', 'normalized', 'Position', [0.02, 0.15, 0.96, 0.6], 'FontSize', 10, ...
              'HorizontalAlignment', 'left', 'BackgroundColor', bg_azul_claro, 'ForegroundColor', [0.25, 0.25, 0.25]);


    p4 = uipanel(h_dialog, 'Title', ' Máquina de Soporte Vectorial (SVM)', 'FontSize', 10, 'FontWeight', 'bold', ...
                 'ForegroundColor', blue_title, 'BackgroundColor', bg_azul_claro, ...
                 'HighlightColor', blue_border, 'ShadowColor', bg_azul_claro, ...
                 'Position', [0.04, 0.33, 0.92, 0.13]);
    uicontrol(p4, 'Style', 'text', 'String', str_svm, ...
              'Units', 'normalized', 'Position', [0.02, 0.15, 0.96, 0.6], 'FontSize', 10, ...
              'HorizontalAlignment', 'left', 'BackgroundColor', bg_azul_claro, 'ForegroundColor', [0.25, 0.25, 0.25]);


    uicontrol(h_dialog, 'Style', 'text', 'String', 'RESULTADO DEL ENSEMBLE (BAGGING):', ...
              'Position', [20, 185, 700, 25], 'FontSize', 11, 'FontWeight', 'bold', ...
              'HorizontalAlignment', 'center', 'BackgroundColor', bg_azul_claro, 'ForegroundColor',  [0.3, 0.3, 0.3]);


    uicontrol(h_dialog, 'Style', 'text', 'String', diagnostico_final, ...
              'Position', [20, 130, 700, 50], 'FontSize', 24, 'FontWeight', 'bold', ...
              'ForegroundColor', color_final, 'HorizontalAlignment', 'center', ...
              'BackgroundColor', bg_azul_claro);


    if ~isempty(texto_secundario_sirs)
        uicontrol(h_dialog, 'Style', 'text', 'String', texto_secundario_sirs, ...
                  'Position', [20, 105, 700, 25], 'FontSize', 11, 'FontWeight', 'bold', ...
                  'ForegroundColor', [0.20, 0.40, 0.65], 'HorizontalAlignment', 'center', ...
                  'BackgroundColor', bg_azul_claro);
    end


    uicontrol(h_dialog, 'Style', 'text', 'String', '⚠️ Se recomienda verificar las gráficas temporales para mayor seguridad.', ...
              'Position', [20, 75, 700, 25], 'FontSize', 10, 'FontAngle', 'italic',...
              'ForegroundColor', [0.4, 0.4, 0.5], 'HorizontalAlignment', 'center', ...
              'BackgroundColor', bg_azul_claro);


    uicontrol(h_dialog, 'Style', 'pushbutton', 'String', 'Entendido / Cerrar Reporte', ...
              'Position', [260, 20, 220, 42], 'FontSize', 11, 'FontWeight', 'bold', ...
              'ForegroundColor', [1, 1, 1], 'BackgroundColor', blue_title,
              'Callback', @(src, ev) close(h_dialog));
end

%% =========================================================================
%% FUNCIÓN: ANÁLISIS DE ESTABILIDAD TEMPORAL
%% =========================================================================
function analizar_estabilidad_temporal(h_fig)
    datos = get(h_fig, 'UserData');
    horas_totales = size(datos.data_global, 1);

    if horas_totales < 2
        msgbox('Se necesitan al menos 2 horas de datos acumulados para analizar la tendencia temporal.', 'Datos Insuficientes', 'warn');
        return;
    end

    prob_sepsis_red = zeros(horas_totales, 1);
    prob_sepsis_knn = zeros(horas_totales, 1);
    prob_sepsis_bayes = zeros(horas_totales, 1);
    horas_eje = 1:horas_totales;

    red_disponible = false; knn_disponible = false; bayes_disponible = false;
    if exist('red_uwu.mat', 'file'); load('red_uwu.mat'); red_disponible = true; end
    if exist('modelo_knn_campeon.mat', 'file'); load('modelo_knn_campeon.mat'); knn_disponible = true; end
    if exist('modelo_bayesiano.mat', 'file') == 2
        load('modelo_bayesiano.mat', 'med_global', 'mad_global', 'X_sep_norm', 'X_sirs_norm', ...
                                     'h_sep', 'h_sirs', 'p_sep', 'p_sirs', ...
                                     'columnas_clave', 'cols_to_log', 'umbral_optimo');
        bayes_disponible = true;
    end

    for t = 1:horas_totales
        datos_parciales = datos.data_global(1:t, :);

        estadisticos_mediciones = [];
        for j = 1:13
            columna_actual = datos_parciales(:, j);
            valores_reales = columna_actual(~isnan(columna_actual));
            if isempty(valores_reales)
                v_mean = 0; v_std = 0; v_min = 0; v_max = 0;
            else
                v_mean = mean(valores_reales); v_min = min(valores_reales); v_max = max(valores_reales);
                if length(valores_reales) > 1; v_std = std(valores_reales); else; v_std = 0; end
            end
            if j == 9; estadisticos_mediciones = [estadisticos_mediciones, v_mean, v_min, v_max];
            else; estadisticos_mediciones = [estadisticos_mediciones, v_mean, v_std, v_min, v_max]; end
        end
        X_paciente = [datos.metadatos.Edad, datos.metadatos.Genero, datos.metadatos.HospTime, estadisticos_mediciones];
        X_paciente(isnan(X_paciente)) = 0;

        if red_disponible
            rango = red.valMax - red.valMin; rango(rango == 0) = 1;
            X_norm = ((red.ymax - red.ymin) * (X_paciente - red.valMin)) ./ rango + red.ymin;
            X_norm(isnan(X_norm)) = red.ymin;
            s_max = @(z) exp(z - max(z, [], 1)) / sum(exp(z - max(z, [], 1)), 1);
            a1 = tanh(red.W1 * X_norm' + red.b1);
            a2 = s_max(red.W2 * a1 + red.b2);
            prob_sepsis_red(t) = a2(1) * 100;
        end

        if knn_disponible
            X_norm_knn = (X_paciente - mu) ./ sigma; X_norm_knn(isnan(X_norm_knn)) = 0;
            distancias = sum(abs(X_train_norm - X_norm_knn), 2);
            [dists, idx] = sort(distancias);
            dists_k = dists(1:31); idx_k = idx(1:31);
            pesos = 1 ./ (dists_k + 1e-5); etiquetas_vecinos = y_train(idx_k);
            fuerza_total = sum(pesos);
            fuerza_sepsis = sum(pesos(etiquetas_vecinos == 2));
            prob_sepsis_knn(t) = (fuerza_sepsis / fuerza_total) * 100;
        end

        if bayes_disponible
            X_pac_bayes = X_paciente(:, columnas_clave);
            for j_b = 1:size(X_pac_bayes, 2)
                if isnan(X_pac_bayes(j_b)) || X_pac_bayes(j_b) == 0
                    X_pac_bayes(j_b) = med_global(j_b);
                end
            end
            X_pac_bayes(:, cols_to_log) = log(max(X_pac_bayes(:, cols_to_log), 0) + 1);
            X_pac_norm_bayes = max(min((X_pac_bayes - med_global) ./ mad_global, 3), -3);

            log_ps = 0; log_pi = 0;
            for j_b = 1:size(X_sep_norm, 2)
                u = (X_sep_norm(:, j_b) - X_pac_norm_bayes(j_b)) / h_sep(j_b);
                ker = exp(-0.5 * u.^2) ./ (sqrt(2 * pi) * h_sep(j_b));
                log_ps = log_ps + log(mean(ker) + 1e-8);
            end
            log_ps = log_ps + log(p_sep);

            for j_b = 1:size(X_sirs_norm, 2)
                u = (X_sirs_norm(:, j_b) - X_pac_norm_bayes(j_b)) / h_sirs(j_b);
                ker = exp(-0.5 * u.^2) ./ (sqrt(2 * pi) * h_sirs(j_b));
                log_pi = log_pi + log(mean(ker) + 1e-8);
            end
            log_pi = log_pi + log(p_sirs);

            max_log = max(log_ps, log_pi);
            prob_sepsis_bayes(t) = (exp(log_ps - max_log) / (exp(log_ps - max_log) + exp(log_pi - max_log))) * 100;
        end
    end


    figure('Name', ['Estabilidad Temporal del Diagnóstico - ', datos.metadatos.Nombre], ...
           'NumberTitle', 'off', ...
           'Position', [300, 200, 650, 420]);
    hold on;
    grid on;


    if red_disponible
        plot(horas_eje, prob_sepsis_red, '-o', 'LineWidth', 2.2, 'Color', [0.85, 0.33, 0.10], 'DisplayName', 'Red Neuronal');
    end
    if knn_disponible
        plot(horas_eje, prob_sepsis_knn, '-s', 'LineWidth', 2.2, 'Color', [0.00, 0.45, 0.74], 'DisplayName', 'KNN');
    end
    if bayes_disponible
        plot(horas_eje, prob_sepsis_bayes, '-d', 'LineWidth', 2.2, 'Color', [0.15, 0.55, 0.25], 'DisplayName', 'Motor Bayesiano');
    end


    line([1, horas_totales], [50, 50], 'Color', [0.85, 0.33, 0.10], 'LineStyle', '--', 'LineWidth', 1.5, 'DisplayName', 'Umbral Red (50%)');
    line([1, horas_totales], [39, 39], 'Color', [0.00, 0.45, 0.74], 'LineStyle', '--', 'LineWidth', 1.5, 'DisplayName', 'Umbral KNN (39%)');
    if bayes_disponible
        line([1, horas_totales], [umbral_optimo*100, umbral_optimo*100], 'Color', [0.15, 0.55, 0.25], 'LineStyle', ':', 'LineWidth', 1.5, 'DisplayName', 'Umbral Bayes');
    end


    ylim([0, 100]);
    xlim([1, max(2, horas_totales)]);
    xlabel('Ventana de Horas de Datos Acumulados', 'FontSize', 11, 'FontWeight', 'bold');
    ylabel('Porcentaje (%) Probabilidad de SEPSIS', 'FontSize', 11, 'FontWeight', 'bold');
    title('Análisis Temporal: ¿En qué hora converge el diagnóstico?', 'FontSize', 12, 'FontWeight', 'bold');
    legend('Location', 'best');
    hold off;
end
