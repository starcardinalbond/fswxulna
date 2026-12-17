///<Description>Задание частоты ITD (рег. 2): линейная скорость → 0…10000 = 0…100 % F0.11 (ТЗ п. 5.1)</Description>
///<GroupName>Перевивка</GroupName>
FUNCTION fFreq : UDINT;
    VAR_INPUT
        rV : REAL;      // линейная скорость, м/мин (модуль; < 0 → 0)
        rR : REAL;      // радиус навоя, м
        rN2 : REAL;     // обороты навоя при 50 Гц, об/мин
        rK : REAL;      // поправка привода k
        rF011 : REAL;   // F0.11, Гц
    END_VAR
    VAR
        rRr : REAL;
        rSp : REAL;
        udiSp : UDINT;
    END_VAR

    rRr := rR;
    IF rRr < 0.05 THEN
        rRr := 0.05;
    END_IF
    IF (rV <= 0.0) OR (rF011 <= 0.0) OR (rN2 <= 0.0) THEN
        rSp := 0.0;
    ELSE
        // f = 50·v / (2π·R·n2ном)·k;  задание = f / F0.11 · 10000
        rSp := 50.0 * rV / (6.2831853 * rRr * rN2) * rK / rF011 * 10000.0;
    END_IF
    IF rSp < 0.0 THEN
        rSp := 0.0;
    END_IF
    IF rSp > 10000.0 THEN
        rSp := 10000.0;
    END_IF
    udiSp := REAL_TO_UDINT(rSp + 0.5);
    IF udiSp > 10000 THEN
        udiSp := 10000;
    END_IF
    fFreq := udiSp;
END_FUNCTION
