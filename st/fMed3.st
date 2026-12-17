///<Description>Медиана трёх чисел</Description>
///<GroupName>Перевивка</GroupName>
FUNCTION fMed3 : REAL;
    VAR_INPUT
        rA : REAL;
        rB : REAL;
        rC : REAL;
    END_VAR
    VAR
        rLo : REAL;
        rHi : REAL;
    END_VAR

    IF rA > rB THEN
        rLo := rB;
        rHi := rA;
    ELSE
        rLo := rA;
        rHi := rB;
    END_IF
    IF rC < rLo THEN
        fMed3 := rLo;
    ELSIF rC > rHi THEN
        fMed3 := rHi;
    ELSE
        fMed3 := rC;
    END_IF
END_FUNCTION
