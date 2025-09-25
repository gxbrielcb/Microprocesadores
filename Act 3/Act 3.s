; DEFINICIONES DE HARDWARE Y MEMORIA
;-----------------------------------
        AREA    Definitions, DATA, READONLY

;--- Registros de control del sistema
CLOCK_CTRL_REG      EQU     0x40021018      ; Dirección de RCC_APB2ENR

;--- Registros del Puerto C
PORTC_CFG_LOW       EQU     0x40011000      ; Dirección de GPIOC_CRL
PORTC_CFG_HIGH      EQU     0x40011004      ; Dirección de GPIOC_CRH
PORTC_INPUT_REG     EQU     0x40011008      ; Dirección de GPIOC_IDR
PORTC_OUTPUT_REG    EQU     0x4001100C      ; Dirección de GPIOC_ODR
PORTC_BIT_SET_RESET EQU     0x40011010      ; Dirección de GPIOC_BSRR

;--- Ubicaciones en SRAM
PROCESS_STATUS_FLAG EQU     0x20000000      ; Flag para indicar si los datos fueron procesados
DATA_BUFFER_START   EQU     0x20000100      ; Inicio del buffer para almacenar datos


; CÓDIGO PRINCIPAL DE LA APLICACIÓN
;----------------------------------
        AREA    Main_Code, CODE, READONLY
        ENTRY
        EXPORT  __main

__main
; --- Rutina de inicialización del sistema ---
System_Setup
        ; Habilitar el reloj para el periférico GPIOC (Bit 4 I/O Port C)
        LDR     R7, =CLOCK_CTRL_REG
        LDR     R6, [R7]
        ORR     R6, R6, #0x10
        STR     R6, [R7]

        ; Configurar PC0 y PC1 (pines 0 y 1) como entradas flotantes
        LDR     R7, =PORTC_CFG_LOW
        LDR     R6, [R7]
        LDR     R5, =0xFFFFFF00 ; Máscara para limpiar los primeros 8 bits
        AND     R6, R6, R5
        LDR     R5, =0x00000044 ; Configuración para entrada flotante
        ORR     R6, R6, R5
        STR     R6, [R7]

        ; Configurar PC13 (pin 13) como salida de 2MHz Push-Pull
        LDR     R7, =PORTC_CFG_HIGH
        LDR     R6, [R7]
        LDR     R5, =0xFF0FFFFF ; Máscara para limpiar bits de config de PC13
        AND     R6, R6, R5
        LDR     R5, =0x00200000 ; Modo salida push-pull 2MHz
        ORR     R6, R6, R5
        STR     R6, [R7]

        B       Reset_State     ; Saltar al estado inicial por defecto


; --- Bucle principal de decisión ---
Monitor_Inputs
        LDR     R7, =PORTC_INPUT_REG
        LDR     R0, [R7]
        AND     R0, R0, #0x03       ; Aislar solo los bits de PC0 y PC1

        ; Evaluar la entrada usando restas sucesivas
        SUBS    R0, R0, #1          ; R0 = entrada - 1
        BEQ     Generate_Data_Task  ; Si entrada era 1, Z=1, saltar a generar
        SUBS    R0, R0, #1          ; R0 = entrada - 2
        BEQ     Sort_Data_Task      ; Si entrada era 2, Z=1, saltar a ordenar

        ; Si no fue 1 ni 2, o era 0 o 3. Si era 0, R0 es ahora -2.
        LDR     R1, =-2
        CMP     R0, R1
        BEQ     Reset_State         ; Si era 0, salta a reiniciar
        B       Monitor_Inputs      ; Si era 3 o cualquier otra cosa, vuelve a leer


; --- Estado de reposo y reinicio ---
Reset_State
        ; Apagar el LED (PC13) usando la parte alta de BSRR (reset)
        LDR     R7, =PORTC_BIT_SET_RESET
        MOV     R6, #(0x2000 << 16) ; Mover el bit de reset a la parte alta
        STR     R6, [R7]

        ; Limpiar la bandera de estado del proceso
        LDR     R7, =PROCESS_STATUS_FLAG
        MOV     R6, #0
        STR     R6, [R7]
        B       Monitor_Inputs


; --- Tarea 1: Generar una secuencia de números ---
Generate_Data_Task
        ; Encender el LED (PC13)
        LDR     R7, =PORTC_BIT_SET_RESET
        MOV     R6, #0x2000
        STR     R6, [R7]

        ; Establecer la bandera de estado a "datos listos"
        LDR     R7, =PROCESS_STATUS_FLAG
        MOV     R6, #1
        STR     R6, [R7]

        ; Algoritmo simple para generar 100 bytes pseudo-aleatorios
        LDR     R8, =DATA_BUFFER_START
        MOV     R9, #100            ; Contador para el bucle (cuenta regresiva)
        MOV     R10, #0xACE1        ; Semilla 1
        MOV     R11, #0x1234        ; Semilla 2

Number_Generation_Loop
        LSL     R10, R10, #3        ; Desplazamiento
        ADD     R10, R10, R11       ; Combinación
        AND     R10, R10, #0xFF     ; Tomar el byte menos significativo
        STRB    R10, [R8]           ; Guardar el byte en el buffer
        ADD     R8, R8, #1          ; Mover el puntero del buffer
        SUBS    R9, R9, #1          ; Decrementar contador
        BNE     Number_Generation_Loop

        B       WaitForReset_Loop   ; Esperar a que la entrada sea 0


; --- Tarea 2: Ordenar la secuencia de números ---
Sort_Data_Task
        ; Verificar si los datos han sido generados antes de ordenar
        LDR     R7, =PROCESS_STATUS_FLAG
        LDR     R6, [R7]
        CMP     R6, #1
        BNE     Reset_State         ; Si la bandera no es 1, no hay nada que ordenar, reiniciar

        ; Algoritmo de ordenamiento por burbuja (Bubble Sort)
        MOV     R3, #99             ; Iteraciones externas (n-1)
Outer_Sort_Loop
        LDR     R4, =DATA_BUFFER_START ; Puntero al inicio del array para cada pasada
        MOV     R5, R3              ; Iteraciones internas
Inner_Sort_Loop
        LDRB    R6, [R4]            ; Cargar valor actual (n)
        LDRB    R7, [R4, #1]!       ; Cargar valor siguiente (n+1) y actualizar puntero
        CMP     R6, R7
        BLE     No_Swap             ; Si n <= n+1, no intercambiar
        ; Intercambiar valores
        STRB    R6, [R4]            ; Guardar el valor mayor en la posición n+1
        SUB     R4, R4, #1          ; Retroceder puntero para corregir
        STRB    R7, [R4]            ; Guardar el valor menor en la posición n
        ADD     R4, R4, #1          ; Avanzar puntero de nuevo
No_Swap
        SUBS    R5, R5, #1          ; Decrementar contador interno
        BNE     Inner_Sort_Loop

        SUBS    R3, R3, #1          ; Decrementar contador externo
        BPL     Outer_Sort_Loop

        ; Encender el LED para indicar que la tarea finalizó
        LDR     R7, =PORTC_BIT_SET_RESET
        MOV     R6, #0x2000
        STR     R6, [R7]
        B       WaitForReset_Loop   ; Esperar a que la entrada sea 0


;--- Bucle de espera común para las tareas ---
WaitForReset_Loop
        LDR     R7, =PORTC_INPUT_REG
        LDR     R0, [R7]
        AND     R0, R0, #0x03       ; Aislar bits de entrada
        CMP     R0, #0x00
        BEQ     Reset_State         ; Si la entrada es 0, reiniciar
        B       WaitForReset_Loop   ; De lo contrario, seguir esperando


        END