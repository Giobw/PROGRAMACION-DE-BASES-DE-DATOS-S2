SET SERVEROUTPUT ON;

-- =========================================================================
-- PUNTO 1: DECLARACIÓN Y ASIGNACIÓN DE VARIABLE BIND
-- =========================================================================
VARIABLE b_mes_proceso VARCHAR2(6);

--bloque anónimo para evitar errores de compilación con el comando EXEC
BEGIN
    :b_mes_proceso := '072024';
END;
/

-- =========================================================================
-- INICIO DEL BLOQUE PRINCIPAL
-- =========================================================================
DECLARE
    -- Variables escalares para cálculos
    v_nombre_completo   VARCHAR2(250);
    v_edad              NUMBER;
    
    -- Variables para almacenar los puntajes
    v_ptje_renta        NUMBER := 0;
    v_ptje_comuna       NUMBER := 0;
    v_ptje_edad         NUMBER := 0;
    v_ptje_tipo_cli     NUMBER := 0;
    v_ptje_total        NUMBER := 0;
    
    -- Variable para construir el correo
    v_correo            VARCHAR2(200);
    
    -- Variables de control de transacciones
    v_contador_procesados NUMBER := 0;
    v_total_clientes      NUMBER := 0;

BEGIN
    -- PUNTO 5: Limpiar la tabla de destino antes de procesar
    EXECUTE IMMEDIATE 'TRUNCATE TABLE DETALLE_DE_CLIENTES';
    
    -- Contar el total de registros en la tabla origen
    SELECT COUNT(*) INTO v_total_clientes FROM CLIENTE;

    -- =========================================================================
    -- PUNTO 2: ESTRUCTURA ITERATIVA (FOR LOOP CURSOR)
    -- =========================================================================
    FOR r_cli IN (
        SELECT c.id_cli, c.numrun_cli, c.pnombre_cli, c.appaterno_cli, c.apmaterno_cli, 
               c.renta, c.fecha_nac_cli, c.id_tipo_cli, co.nombre_comuna
        FROM CLIENTE c
        JOIN COMUNA co ON c.id_comuna = co.id_comuna
        JOIN TIPO_CLIENTE tc ON c.id_tipo_cli = tc.id_tipo_cli
    ) LOOP
        
        -- Concatenar el nombre (Primer Nombre + Apellido Paterno + Apellido Materno)
        v_nombre_completo := r_cli.pnombre_cli || ' ' || r_cli.appaterno_cli || ' ' || r_cli.apmaterno_cli;
        
        -- Calcular la edad exacta con TRUNC
        v_edad := TRUNC(MONTHS_BETWEEN(SYSDATE, r_cli.fecha_nac_cli) / 12);
        
        -- =========================================================================
        -- PUNTO 3: ESTRUCTURAS CONDICIONALES DE NEGOCIO
        -- =========================================================================
        
        -- A. Puntaje por Renta
        IF r_cli.renta <= 500000 THEN 
            v_ptje_renta := 10;
        ELSIF r_cli.renta <= 900000 THEN 
            v_ptje_renta := 20;
        ELSIF r_cli.renta <= 1500000 THEN 
            v_ptje_renta := 30;
        ELSE 
            v_ptje_renta := 40;
        END IF;
        
        -- B. Puntaje por Comuna (CASE)
        CASE UPPER(r_cli.nombre_comuna)
            WHEN 'SANTIAGO' THEN v_ptje_comuna := 15;
            WHEN 'PROVIDENCIA' THEN v_ptje_comuna := 20;
            WHEN 'LAS CONDES' THEN v_ptje_comuna := 25;
            WHEN 'LA REINA' THEN v_ptje_comuna := 20;
            ELSE v_ptje_comuna := 10;
        END CASE;
        
        -- C. Puntaje por Edad
        IF v_edad < 30 THEN 
            v_ptje_edad := 15;
        ELSIF v_edad <= 50 THEN 
            v_ptje_edad := 25;
        ELSE 
            v_ptje_edad := 20;
        END IF;
        
        -- D. Puntaje por Tipo Cliente (B = VIP, D = Extranjero)
        IF r_cli.id_tipo_cli IN ('B', 'D') THEN 
            v_ptje_tipo_cli := 30;
        ELSE 
            v_ptje_tipo_cli := 10;
        END IF;
        
        -- Sumatoria Final
        v_ptje_total := v_ptje_renta + v_ptje_comuna + v_ptje_edad + v_ptje_tipo_cli;
        
        -- E. Construcción del correo corporativo (Letra 1er nombre + Ap. Paterno + RUN)
        v_correo := LOWER(SUBSTR(r_cli.pnombre_cli, 1, 1) || r_cli.appaterno_cli || r_cli.numrun_cli || '@logiandcarg.cl');
        
        -- =========================================================================
        -- PUNTO 5: SENTENCIA DML (INSERT)
        -- =========================================================================
        INSERT INTO DETALLE_DE_CLIENTES (
            IDC, RUT, CLIENTE, EDAD, PUNTAJE, CORREO_CORP, PERIODO
        ) VALUES (
            r_cli.id_cli, r_cli.numrun_cli, v_nombre_completo, v_edad, v_ptje_total, v_correo, :b_mes_proceso
        );
        
        -- Incrementar contador
        v_contador_procesados := v_contador_procesados + 1;
        
    END LOOP;
    
    -- =========================================================================
    -- PUNTO 6: CONTROL DE TRANSACCIONES (COMMIT / ROLLBACK)
    -- =========================================================================
    IF v_contador_procesados = v_total_clientes AND v_total_clientes > 0 THEN
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('>>> ÉXITO: Se procesaron y guardaron ' || v_contador_procesados || ' clientes.');
    ELSE
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('>>> ERROR: Diferencia de registros. Se ejecutó ROLLBACK.');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('>>> ERROR CRÍTICO SQL: ' || SQLERRM);
END;
/