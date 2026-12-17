///<Description>Ограничение rX диапазоном rLo…rHi</Description>
///<GroupName>Перевивка</GroupName>
FUNCTION fLim : REAL;
    VAR_INPUT
        rX : REAL;
        rLo : REAL;
        rHi : REAL;
    END_VAR

    IF rX < rLo THEN
        fLim := rLo;
    ELSIF rX > rHi THEN
        fLim := rHi;
    ELSE
        fLim := rX;
    END_IF
END_FUNCTION
