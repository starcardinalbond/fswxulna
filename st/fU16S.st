///<Description>REAL → 16 бит со знаком (дополнительный код в UDINT) для СП310</Description>
///<GroupName>Перевивка</GroupName>
FUNCTION fU16S : UDINT;
    VAR_INPUT
        rX : REAL;
    END_VAR
    VAR
        rA : REAL;
        udiA : UDINT;
    END_VAR

    rA := ABS(rX) + 0.5;
    IF rA > 32767.0 THEN
        rA := 32767.0;
    END_IF
    udiA := REAL_TO_UDINT(rA);
    IF udiA > 32767 THEN
        udiA := 32767;
    END_IF
    IF (rX < 0.0) AND (udiA > 0) THEN
        fU16S := 65536 - udiA;
    ELSE
        fU16S := udiA;
    END_IF
END_FUNCTION
