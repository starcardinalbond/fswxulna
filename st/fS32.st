///<Description>32 бит со знаком (дополнительный код в UDINT) → REAL</Description>
///<GroupName>Перевивка</GroupName>
FUNCTION fS32 : REAL;
    VAR_INPUT
        udiX : UDINT;
    END_VAR

    IF udiX >= 2147483648 THEN
        fS32 := -(UDINT_TO_REAL(4294967295 - udiX) + 1.0);
    ELSE
        fS32 := UDINT_TO_REAL(udiX);
    END_IF
END_FUNCTION
