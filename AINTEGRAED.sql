--PACKAGE PUBLICO 
CREATE OR REPLACE PACKAGE PKG_CALCULO_MULTAS 
AS
    FUNCTION FN_DIAS_ATRASO(P_FECHA_VENC DATE) RETURN NUMBER;
    FUNCTION FN_PORC_MULTA(P_DIAS_ATRASO NUMBER) RETURN NUMBER;
END PKG_CALCULO_MULTAS;

--------------------------------------------------------------------------------
--PACKAGE PRIVADO (CUERPO)
CREATE OR REPLACE PACKAGE BODY PKG_CALCULO_MULTAS 
AS

    -- Calcula días de diferencia, si es negativo retorna 0
    FUNCTION FN_DIAS_ATRASO(P_FECHA_VENC DATE) 
    RETURN NUMBER 
    IS
         V_DIAS NUMBER;
    BEGIN
         V_DIAS := TRUNC(SYSDATE - P_FECHA_VENC);
        RETURN GREATEST(V_DIAS, 0);
    END FN_DIAS_ATRASO;

    -- Busca el porcentaje en la tabla de rangos
    FUNCTION FN_PORC_MULTA(P_DIAS_ATRASO NUMBER) 
    RETURN NUMBER 
    IS
        V_PORCENTAJE NUMBER;
    BEGIN
        SELECT PORC_MA
        INTO  V_PORCENTAJE
        FROM MULTA_ATRASO
        WHERE TRUNC(SYSDATE) BETWEEN FINI_VIG_MA AND FTER_VIG_MA
          AND  P_DIAS_ATRASO BETWEEN TOT_DIAS_INF_MA AND TOT_DIAS_SUP_MA;
        
        RETURN V_PORCENTAJE;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 0; -- Retorna 0 si no encuentra tramo (sin multa)
    END FN_PORC_MULTA;

END PKG_CALCULO_MULTAS;
/

--------------------------------------------------------------------------------

-- Función para obtener nombre del Administrador según el Edificio
CREATE OR REPLACE FUNCTION FN_NOM_ADMINISTRADOR(P_ID_EDIF NUMBER) 
RETURN VARCHAR2 
IS
     V_NOMBRE VARCHAR2(200);
    V_MENSAJE_ERROR VARCHAR2(200);
BEGIN
    SELECT TRIM(NVL(A.PNOMBRE_ADM,'')||' '||NVL(A.APPATERNO_ADM,''))
    INTO V_NOMBRE
    FROM EDIFICIO E
    JOIN ADMINISTRADOR A ON A.NUMRUN_ADM = E.NUMRUN_ADM
    WHERE E.ID_EDIF =  P_ID_EDIF;
    
    RETURN V_NOMBRE;
EXCEPTION
    WHEN OTHERS THEN 
    V_MENSAJE_ERROR := SQLERRM;
    
    INSERT INTO LOG_ERRORES
    VALUES(SQ_ERROR.NEXTVAL,'FN_NOM_ADMINISTRADOR',V_MENSAJE_ERROR);
    RETURN '***SIN NOMBRE***';
END FN_NOM_ADMINISTRADOR;


--------------------------------------------------------------------------------

-- Función para obtener nombre del Responsable
CREATE OR REPLACE FUNCTION FN_NOM_RESPONSABLE(P_RUN_RESP NUMBER) 
RETURN VARCHAR2 IS
    V_MENSAJE_ERROR VARCHAR2(200);
    V_NOMBRE VARCHAR2(200);
BEGIN
    SELECT TRIM(NVL(PNOMBRE_RPGC,'')||' '||NVL(APPATERNO_RPGC,''))
    INTO V_NOMBRE
    FROM RESPONSABLE_PAGO_GASTO_COMUN
    WHERE NUMRUN_RPGC = P_RUN_RESP;
    
    RETURN V_NOMBRE;
EXCEPTION
    WHEN OTHERS THEN
   V_MENSAJE_ERROR := SQLERRM;
    
    INSERT INTO LOG_ERRORES
    VALUES(SQ_ERROR.NEXTVAL,'FN_NOM_RESPONSABLE',V_MENSAJE_ERROR);
    RETURN '***SIN NOMBRE***';
END FN_NOM_RESPONSABLE;


--------------------------------------------------------------------------------


CREATE OR REPLACE PROCEDURE SP_PROCESAR_PAGO_CERO (p_periodo NUMBER) IS
    
    CURSOR C_GASTOS IS
        SELECT ID_EDIF, NRO_DEPTO, NUMRUN_RPGC, FECHA_HASTA_GC, MONTO_TOTAL_GC
        FROM GASTO_COMUN
        WHERE ANNO_MES_PCGC = p_periodo
          AND MONTO_ATRASADO_GC > 0;

    -- Variables
    V_DIAS_ATRASO NUMBER;
    V_PORC_MULTA  NUMBER;
    V_MONTO_MULTA NUMBER;
    V_NOM_ADM     VARCHAR2(200);
    V_NOM_RESP  VARCHAR2(200);
    V_NOM_EDIF  VARCHAR2(100);
    V_RUN_ADM   VARCHAR2(100);
  

BEGIN
    -- Limpiamos la tabla de destino
    EXECUTE IMMEDIATE 'TRUNCATE TABLE GASTO_COMUN_PAGO_CERO';
    EXECUTE IMMEDIATE 'TRUNCATE TABLE LOG_ERRORES';
    
    

    
    FOR REG_DATOS IN C_GASTOS LOOP
        
        -- Usamos el Package
        V_DIAS_ATRASO := PKG_CALCULO_MULTAS.FN_DIAS_ATRASO(REG_DATOS.FECHA_HASTA_GC);
        V_PORC_MULTA := PKG_CALCULO_MULTAS.FN_PORC_MULTA(V_DIAS_ATRASO);

        
        
        V_MONTO_MULTA := ROUND(REG_DATOS.MONTO_TOTAL_GC * V_PORC_MULTA);

        --Usamos las funciones almacenadas
        V_NOM_RESP := FN_NOM_RESPONSABLE(REG_DATOS.NUMRUN_RPGC);
        V_NOM_ADM := FN_NOM_ADMINISTRADOR(REG_DATOS.ID_EDIF);
        
        -- Obtener nombre edificio y run admin
        SELECT NOMBRE_EDIF, 
        NUMRUN_ADM 
        INTO V_NOM_EDIF, V_RUN_ADM
        FROM EDIFICIO 
        WHERE ID_EDIF = REG_DATOS.ID_EDIF;

        --Inserción final SIN FECHA_REGISTRO
        INSERT INTO GASTO_COMUN_PAGO_CERO 
        (ANNO_MES_PCGC, ID_EDIF, NOMBRE_EDIF, 
         RUN_ADMINISTRADOR, NOMBRE_ADMNISTRADOR,
         NRO_DEPTO, RUN_RESPONSABLE_PAGO_GC, NOMBRE_RESPONSABLE_PAGO_GC, 
         VALOR_MULTA_PAGO_CERO, OBSERVACION) 
        VALUES 
        (P_PERIODO, REG_DATOS.ID_EDIF,V_NOM_EDIF, 
         V_RUN_ADM, V_NOM_ADM,
         REG_DATOS.NRO_DEPTO, REG_DATOS.NUMRUN_RPGC, V_NOM_RESP, 
         V_MONTO_MULTA,
         'DIAS='||V_DIAS_ATRASO||' PORC='||V_PORC_MULTA);
             
    END LOOP;

    COMMIT;
    
EXCEPTION
    WHEN OTHERS THEN
    ROLLBACK;
        DECLARE
            PRAGMA AUTONOMOUS_TRANSACTION;
            V_COD_ERROR  NUMBER;
            V_MSG_ERROR  VARCHAR2(4000);
    BEGIN
     V_COD_ERROR := SQLCODE;
      V_MSG_ERROR := SQLERRM;
      
      -- insertar con las variables
      INSERT INTO LOG_ERRORES
        ( NOMBRE_SUBPROGRAMA, MENSAJE_ERROR)
      VALUES
        (
         'SP_PROCESAR_PAGO_CERO',
         'COD=' || v_cod_error || ' MSG=' || v_msg_error);
          
         COMMIT; 
         
    END;

    
END;
/

--------------------------------------------------------------------------------

CREATE OR REPLACE TRIGGER TRG_AUDIT_PAGO_CERO
BEFORE INSERT ON GASTO_COMUN_PAGO_CERO
FOR EACH ROW
BEGIN
    
    :NEW.FECHA_REGISTRO := SYSDATE;
END;
/

--------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER TRG_SEGURIDAD_ADM
BEFORE INSERT ON ADMINISTRADOR 
BEGIN
    IF (TO_CHAR(SYSDATE,'HH24:MI') NOT BETWEEN '08:00' AND '22:00') THEN
          RAISE_APPLICATION_ERROR(-20501, 'Se debe insertar en tabla ADMINISTRADOR  durante horas de trabajo.');
    END IF;
END;


--------------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER TRG_VALIDA_DML 
BEFORE INSERT OR UPDATE OR DELETE ON GASTO_COMUN_PAGO_CERO
BEGIN
     IF TO_CHAR(SYSDATE,'HH24')  NOT BETWEEN '08:00' AND '22:00' THEN
           IF DELETING THEN 
               RAISE_APPLICATION_ERROR(-20502, 'Se debe eliminar desde tabla GASTO_COMUN_PAGO_CERO durante horas de trabajo.');
           ELSIF INSERTING THEN 
                RAISE_APPLICATION_ERROR(-20500, 'Se debe insertar en tabla GASTO_COMUN_PAGO_CERO solo durante horas de trabajo.');
           ELSIF UPDATING('VALOR_MULTA_PAGO_CERO') THEN
               RAISE_APPLICATION_ERROR(-20503, 'Se debe actualizar VALOR_MULTA_PAGO_CERO durante horas de trabajo.');
           END IF;
     END IF;
END;


--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;
BEGIN
    SP_PROCESAR_PAGO_CERO(202603);
END;
/
