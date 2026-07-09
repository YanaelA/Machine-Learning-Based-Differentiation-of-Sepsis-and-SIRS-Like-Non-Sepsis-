# -*- coding: utf-8 -*-
"""
Created on Fri May 15 11:58:23 2026

@author: alan04
"""

import pandas as pd
import os

# 1. Configuración de rutas
base_path = r'C:\Users\alan0\Documents\adqui'
archivo_entrada = os.path.join(base_path, 'NoSepsis.csv')

# 2. Cargar base de datos
df = pd.read_csv(archivo_entrada)

# 3. Definición de la lógica SIRS manual
def evaluar_sirs(row):
    puntos = 0
    
    # Criterio 1: Frecuencia Cardíaca (> 90)
    if row['HR_mean'] > 90:
        puntos += 1
        
    # Criterio 2: Temperatura (> 38 o < 36)
    if row['Temp_mean'] > 38 or row['Temp_mean'] < 36:
        puntos += 1
        
    # Criterio 3: Frecuencia Respiratoria (> 20)
    if row['Resp_mean'] > 20:
        puntos += 1
        
    # Criterio 4: Glóbulos Blancos (> 12 o < 4) 
    # Nota: En NoSepsis suelen venir en unidades de k/µL (ej: 12.0)
    if row['WBC_mean'] > 12 or row['WBC_mean'] < 4:
        puntos += 1
    
    # Retorna True si cumple 2 o más criterios
    return puntos >= 2

# 4. Aplicar la evaluación a cada fila
# Creamos una máscara booleana basada en la función
es_sirs = df.apply(evaluar_sirs, axis=1)

# 5. Separar el DataFrame original
df_sirs_manual = df[es_sirs]
df_sanos_manual = df[~es_sirs]

# 6. Guardar los archivos
path_sirs = os.path.join(base_path, 'Manual_Pacientes_SIRS.csv')
path_sanos = os.path.join(base_path, 'Manual_Pacientes_Sanos.csv')

df_sirs_manual.to_csv(path_sirs, index=False)
df_sanos_manual.to_csv(path_sanos, index=False)

print("--- CLASIFICACIÓN MANUAL COMPLETADA ---")
print(f"Pacientes que cumplen criterios SIRS (>=2): {len(df_sirs_manual)}")
print(f"Pacientes estables (<2): {len(df_sanos_manual)}")
print(f"Archivos guardados en: {base_path}")