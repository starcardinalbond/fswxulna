///<Description>Натяжение основы перевивочной машины: старт, регулятор, перекос, защиты (ТЗ версии 8)</Description>
///<GroupName>Перевивка</GroupName>
FUNCTION_BLOCK fbNatyazhenie

// Шаги (выход udiPStep): 0 СТОП, 1 выбор провиса, 2 натяг, 3 отмотка, 4 выдержка, 5 разгон,
// 6 работа, 7 торможение, 8 назад, 9 авария 9А, 10 авария 9Б, 11 натяг вперёд (1П), 12 ослабление (4О).
// Аварии (udiPAlarm): 1 перенатяг, 2 перенатяг абсолютный, 3 обрыв/провис, 4 нить не натягивается,
// 5 нет связи с весами, 6 нет связи с WJ150, 7 веса не обновляются, 8 нет связи с А1, 9 нет связи с А2,
// 10 ошибка А1, 11 ошибка А2, 12 энкодер.
// Предупреждения (udiPWarn, биты): 0 перекос больше предела компенсации, 1 момент,
// 2 нет связи с весами, 3 с WJ150, 4 с А1, 5 с А2.

VAR_INPUT
    // --- Панель СП310 ---
    udiN : UDINT;           // скорость 0…9, 0 = стоп
    udiS : UDINT;           // уставка натяжения, Н
    udiCmd : UDINT;         // бит 0 «Назад» (держать), бит 1 «Сброс метров», бит 2 «Сброс аварии»
    udiDvd0 : UDINT;        // D_вд_нач, мм — из окна «Сброс метров»; 0 = rDvd0Def
    // --- Кнопки на входах ПР102 ---
    xStart : BOOL;          // «Пуск», НО
    xStopNc : BOOL;         // «Стоп», НЗ: TRUE = работа разрешена
    // --- Весы, адрес 5: рег. 0–1 и 2–3 (32 бит со знаком) ---
    udiVesL : UDINT;        // левый датчик
    udiVesR : UDINT;        // правый датчик
    xOkVes : BOOL;          // переменная статуса опроса: TRUE = связь есть
    // --- WJ150, адрес 50: рег. 16–17 (32 бит со знаком) ---
    udiEnc : UDINT;
    xOkEnc : BOOL;
    // --- ПЧ А1 (ведущий), адрес 30 ---
    udiA1Stat : UDINT;      // рег. 32
    udiA1Err : UDINT;       // рег. 33
    udiA1Rpm : UDINT;       // рег. 40, об/мин двигателя
    xOkA1 : BOOL;
    // --- ПЧ А2 (ведомый), адрес 20 ---
    udiA2Stat : UDINT;
    udiA2Err : UDINT;
    udiA2Rpm : UDINT;
    xOkA2 : BOOL;
    // --- Сохранённое: энергонезависимые переменные схемы, замкнуты с выходами rMem*Out ---
    rMemRvsh : REAL;
    rMemRvd : REAL;
    rMemIrab : REAL;
    rMemLgrad : REAL;
    udiMemFlags : UDINT;    // бит 0 — R_вд измерен
    // --- Регулятор (подбираются на машине, ТЗ п. 6.2) ---
    rKp : REAL;             // (м/мин)/Н
    rKi : REAL;             // (м/мин)/(Н·с)
END_VAR

VAR_OUTPUT
    // --- ПЧ ---
    udiA1Cmd : UDINT;       // в рег. 1 А1: 1 вперёд, 2 назад, 3 стоп, 5 сброс ошибки
    udiA1Frq : UDINT;       // в рег. 2 А1: 0…10000
    udiA2Cmd : UDINT;
    udiA2Frq : UDINT;
    udiEncRst : UDINT;      // в рег. 67 WJ150: 10 на 0,5 с при «Сброс метров», иначе 0
    // --- Панель (знаковые — 16 бит, дополнительный код; L — 32 бит) ---
    udiPT : UDINT;          // T, Н, фильтр 1 с
    udiPTl : UDINT;         // Тл, Н
    udiPTp : UDINT;         // Тп, Н
    udiPs : UDINT;          // s, 0,1 %
    udiPLamps : UDINT;      // лампы перекоса: бит 3 центр, 2…0 влево, 4…6 вправо
    udiPComp : UDINT;       // компенсация S_д/S − 1, 0,1 %
    udiPSd : UDINT;         // S_д, Н
    udiPL : UDINT;          // L, 0,01 м
    udiPv : UDINT;          // v, 0,1 м/мин
    udiPDvsh : UDINT;       // D_вщ, мм
    udiPDvd : UDINT;        // D_вд, мм
    udiPStep : UDINT;
    udiPAlarm : UDINT;
    udiPWarn : UDINT;
    udiPPer : UDINT;        // период весов, мс
    udiPTm : UDINT;         // точка диаграммы: T за последний метр, Н
    udiPTlm : UDINT;
    udiPTpm : UDINT;
    // --- Сохраняемое (меняется только при останове и «Сброс метров») ---
    rMemRvshOut : REAL;
    rMemRvdOut : REAL;
    rMemIrabOut : REAL;
    rMemLgradOut : REAL;
    udiMemFlagsOut : UDINT;
END_VAR

VAR
    // ================= ПАРАМЕТРЫ НАЛАДЧИКА (ТЗ п. 13) =================
    rKN : REAL := 6.934;            // Н/кг (обе ветви под 45°)
    rVesDiv : REAL := 83.0;         // сырое значение весов / 83 = кг
    // V1…V9, м/мин — ВРЕМЕННО: скорости старого проекта на пустом ведущем (вопрос 3)
    aV : ARRAY[1..9] OF REAL := [1.55, 2.71, 3.87, 5.03, 6.19, 7.35, 8.51, 9.67, 11.6];
    rTvybMin : REAL := 100.0;       // Н, T_выб = max(0,05·S; это)
    rKnatyag : REAL := 0.98;        // порог натяга, ×S
    rKvydLo : REAL := 0.95;         // допуск выдержки, ×S
    rKvydHi : REAL := 1.10;
    rLmin : REAL := 1.5;            // м
    rLzap : REAL := 3.0;
    rLizm : REAL := 2.0;
    rLwin1 : REAL := 0.4;           // первое окно R_вд, м
    rLwin : REAL := 1.0;
    rDvd0Def : REAL := 600.0;       // мм — уточнить (вопрос 2)
    rDRmax : REAL := 0.005;         // м за окно
    rTau : REAL := 0.04;            // с
    rB : REAL := 0.20;
    rDb : REAL := 0.01;             // мёртвая зона, ×S
    rDvK : REAL := 0.15;            // предел Δv, ×v
    rDvMin : REAL := 0.3;           // Δv_мин, м/мин
    rDvRate : REAL := 2.0;          // скорость изменения Δv, м/мин за с
    rImax : REAL := 2.0;            // предел интегратора, м/мин
    rTrazg : REAL := 5.0;           // с, наладка
    rTtorm : REAL := 1.0;
    rTavar : REAL := 0.5;
    rTvyd : REAL := 0.5;
    rTnatyag : REAL := 30.0;
    rTsbr : REAL := 0.5;
    rKover : REAL := 1.2;
    rDTover : REAL := 300.0;        // Н
    rTabs : REAL := 8000.0;         // Н — уточнить по редукторам и датчикам
    rTside : REAL := 6000.0;        // Н на сторону — уточнить
    rKobr : REAL := 0.5;            // обрыв, ×S_д
    rTmin : REAL := 100.0;          // Н
    rSmax : REAL := 0.5;
    rSk1 : REAL := 0.02;            // ступени перекоса
    rSk2 : REAL := 0.05;
    rSk3 : REAL := 0.10;
    rKA1 : REAL := 1.0;             // поправка привода k
    rKA2 : REAL := 1.0;
    rF011A1 : REAL := 50.0;         // Гц
    rF011A2 : REAL := 50.0;
    rN2A1 : REAL := 24.6;           // об/мин навоя при 50 Гц
    rN2A2 : REAL := 24.5;
    rMA1 : REAL := 2778.0;          // Н·м
    rMA2 : REAL := 2051.0;
    rIred : REAL := 59.059;
    rEncStep : REAL := 0.00040820;  // 0,418 / 1024 м на импульс
    rRmin : REAL := 0.07;           // м
    rRmax : REAL := 0.75;
    rTencStill : REAL := 2.0;       // с
    rTvesStale : REAL := 0.5;
    rTlink : REAL := 3.0;           // после включения связь не проверяется, с
    rTpanel : REAL := 0.5;
    rLmeter : REAL := 1.0;          // период диаграммы, м

    // ================= СОСТОЯНИЕ =================
    xInit : BOOL := FALSE;
    udiNow : UDINT;
    udiTprev : UDINT;
    rDt : REAL;
    rTon : REAL;
    udiStep : UDINT := 0;
    udiStepLast : UDINT := 99;
    xEntry : BOOL;
    rTstep : REAL;
    udiFrom : UDINT;
    udiAlarm : UDINT;
    udiNew : UDINT;
    xNewB : BOOL;
    xOverMode : BOOL;
    xStopped : BOOL;
    xResetting : BOOL;
    rTrst : REAL;
    // команды
    xStartPrev : BOOL;
    xStartEdge : BOOL;
    xRev : BOOL;
    xRevPrev : BOOL;
    xRevEdge : BOOL;
    xRstL : BOOL;
    xRstLPrev : BOOL;
    xRstLEdge : BOOL;
    xRstA : BOOL;
    xRstAPrev : BOOL;
    xRstAEdge : BOOL;
    xStopReq : BOOL;
    rS : REAL;
    udiNn : UDINT;
    rV1s : REAL;
    rVvyb : REAL;
    rVpolz : REAL;
    rVn : REAL;
    // весы
    udiVesLPrev : UDINT;
    udiVesRPrev : UDINT;
    xFresh : BOOL;
    rVesAge : REAL;
    rVesStale : REAL;      // для аварии 7: сбрасывается и свежим отсчётом, и входом в шаг
    xVesFirst : BOOL := TRUE;
    rVesPer : REAL;
    rVesPerShow : REAL;
    rTl1 : REAL;
    rTl2 : REAL;
    rTl3 : REAL;
    rTp1 : REAL;
    rTp2 : REAL;
    rTp3 : REAL;
    rTl : REAL;
    rTp : REAL;
    rT : REAL;
    rTf : REAL;
    rTlf : REAL;
    rTpf : REAL;
    rSb : REAL;
    rSs : REAL;
    rSd : REAL := 100.0;
    udiOverCnt : UDINT;
    udiBrkCnt : UDINT;
    // энкодер
    udiEncPrev : UDINT;
    rL : REAL;
    rDL : REAL;
    rWinL : REAL;
    rWinT : REAL;
    rV : REAL;
    rEncStill : REAL;
    xEncLost : BOOL;
    xDLcounted : BOOL;
    rEncRstT : REAL;
    // радиусы
    rRvsh : REAL := 0.075;
    rRvd : REAL := 0.3;
    xRvdOk : BOOL;
    rRwL : REAL;
    rPhi1 : REAL;
    rPhi2 : REAL;
    rRnew : REAL;
    // ход
    xDrive : BOOL;
    xBack : BOOL;
    rVref : REAL;
    rVtgt : REAL;
    rAup : REAL;
    rAdn : REAL;
    rAcur : REAL;
    rVmax1 : REAL;
    rVmax2 : REAL;
    udiDvMode : UDINT;
    rDv : REAL;
    rDvCmd : REAL;
    rIrab : REAL;
    rIotm : REAL;
    rI0 : REAL;
    rInew : REAL;
    rE : REAL;
    rTreg : REAL;
    rLim : REAL;
    rU : REAL;
    xUnwDone : BOOL;
    rLotm : REAL;
    rUnw : REAL;
    rTsinceStart : REAL;
    xStopping : BOOL;
    rLgrad : REAL;
    udiC1 : UDINT;
    udiC2 : UDINT;
    rV1 : REAL;
    rV2 : REAL;
    // панель и прочее
    rTpan : REAL;
    rMsL : REAL;
    rMsT : REAL;
    rMsTl : REAL;
    rMsTp : REAL;
    rTm : REAL;
    rTlm : REAL;
    rTpm : REAL;
    udiWarn : UDINT;
    udiLv : UDINT;
    udiLamps : UDINT;
    xSave : BOOL;
    xErrA1 : BOOL;
    xErrA2 : BOOL;
    rTmp : REAL;
    udiTmp : UDINT;
END_VAR

// =====================================================================
// 0. Время цикла
// =====================================================================
udiNow := TIME_TO_UDINT(GET_TIME());
IF NOT xInit THEN
    udiTprev := udiNow;
END_IF
rDt := UDINT_TO_REAL(udiNow - udiTprev) / 1000.0;
udiTprev := udiNow;
IF rDt > 0.5 THEN
    rDt := 0.5;
END_IF
IF rTon < 100.0 THEN
    rTon := rTon + rDt;
END_IF

// =====================================================================
// 1. После включения — восстановить сохранённое
// =====================================================================
IF NOT xInit THEN
    xInit := TRUE;
    rRvsh := rMemRvsh;
    IF (rRvsh < rRmin) OR (rRvsh > rRmax) THEN
        rRvsh := 0.075;
    END_IF
    rRvd := rMemRvd;
    IF (rRvd < rRmin) OR (rRvd > rRmax) THEN
        rRvd := rDvd0Def / 2000.0;
    END_IF
    rIrab := fLim(rMemIrab, -rImax, rImax);
    rLgrad := rMemLgrad;
    IF rLgrad < 0.0 THEN
        rLgrad := 0.0;
    END_IF
    xRvdOk := (udiMemFlags MOD 2) = 1;
    udiVesLPrev := udiVesL;
    udiVesRPrev := udiVesR;
    udiEncPrev := udiEnc;
END_IF

// =====================================================================
// 2. Команды
// =====================================================================
xStartEdge := xStart AND NOT xStartPrev;
xStartPrev := xStart;
xRev := (udiCmd MOD 2) = 1;
xRevEdge := xRev AND NOT xRevPrev;
xRevPrev := xRev;
xRstL := ((udiCmd / 2) MOD 2) = 1;
xRstLEdge := xRstL AND NOT xRstLPrev;
xRstLPrev := xRstL;
xRstA := ((udiCmd / 4) MOD 2) = 1;
xRstAEdge := xRstA AND NOT xRstAPrev;
xRstAPrev := xRstA;

xStopReq := (NOT xStopNc) OR (udiN = 0);
rS := UDINT_TO_REAL(udiS);
IF rS < 100.0 THEN
    rS := 100.0;
END_IF
udiNn := udiN;
IF udiNn > 9 THEN
    udiNn := 9;
END_IF
rV1s := aV[1];
rVvyb := 0.5 * rV1s;
rVpolz := 0.1 * rV1s;

// =====================================================================
// 3. Натяжение (ТЗ п. 4.1)
// =====================================================================
xFresh := FALSE;
rVesAge := rVesAge + rDt;
rVesStale := rVesStale + rDt;
IF rVesAge > 60.0 THEN
    rVesAge := 60.0;
END_IF
IF xOkVes AND ((udiVesL <> udiVesLPrev) OR (udiVesR <> udiVesRPrev)) THEN
    xFresh := TRUE;
    udiVesLPrev := udiVesL;
    udiVesRPrev := udiVesR;
    rVesPerShow := rVesAge;
    rVesPer := rVesAge;
    IF rVesPer > 0.5 THEN
        rVesPer := 0.5;
    END_IF
    rVesAge := 0.0;
    rVesStale := 0.0;
    rTl3 := rTl2;
    rTl2 := rTl1;
    rTl1 := rKN * fS32(udiVesL) / rVesDiv;
    rTp3 := rTp2;
    rTp2 := rTp1;
    rTp1 := rKN * fS32(udiVesR) / rVesDiv;
    IF xVesFirst THEN
        // первый отсчёт после включения — во все ячейки медианы и в фильтры
        xVesFirst := FALSE;
        rTl2 := rTl1;
        rTl3 := rTl1;
        rTp2 := rTp1;
        rTp3 := rTp1;
        rTlf := rTl1;
        rTpf := rTp1;
        rTf := rTl1 + rTp1;
    END_IF
    rTl := fMed3(rTl1, rTl2, rTl3);
    rTp := fMed3(rTp1, rTp2, rTp3);
    rT := rTl + rTp;
    // быстрый перекос: без деления на малое T, модуль не больше rSmax
    IF rT < rTmin THEN
        rSb := 0.0;
    ELSE
        rSb := fLim((rTp - rTl) / rT, -rSmax, rSmax);
    END_IF
END_IF
rTmp := rDt / (1.0 + rDt);
rTf := rTf + (rT - rTf) * rTmp;
rTlf := rTlf + (rTl - rTlf) * rTmp;
rTpf := rTpf + (rTp - rTpf) * rTmp;
// медленный перекос — индикация, только на установившейся скорости
IF (udiStep = 6) AND (rVref >= rVtgt - 0.001) AND (rT >= rTmin) THEN
    rSs := rSs + (rSb - rSs) * rDt / (3.0 + rDt);
END_IF

// =====================================================================
// 4. Длина и скорость (ТЗ п. 4.2)
// =====================================================================
rDL := 0.0;
xDLcounted := FALSE;
IF (rEncRstT > 0.0) OR (rTon < rTlink) THEN
    // сброс счёта WJ150 (10 на 0,5 с, ещё 0,5 с) и первые секунды после включения —
    // только пересинхронизация, без прироста длины
    IF rEncRstT > 0.0 THEN
        rEncRstT := rEncRstT - rDt;
    END_IF
    IF rEncRstT > 0.5 THEN
        udiEncRst := 10;
    ELSE
        udiEncRst := 0;
    END_IF
    udiEncPrev := udiEnc;
    rEncStill := 0.0;
    xEncLost := FALSE;
ELSIF xOkEnc THEN
    udiEncRst := 0;
    IF udiEnc <> udiEncPrev THEN
        rDL := fS32(udiEnc - udiEncPrev) * rEncStep;
        udiEncPrev := udiEnc;
        rEncStill := 0.0;
    ELSE
        rEncStill := rEncStill + rDt;
    END_IF
    // после потери связи пропущенный прирост вперёд — целиком в L_град
    IF xEncLost THEN
        xEncLost := FALSE;
        IF rDL > 0.0 THEN
            rLgrad := rLgrad + rDL;
            xDLcounted := TRUE;
        END_IF
    END_IF
ELSE
    udiEncRst := 0;
    xEncLost := TRUE;
    rEncStill := 0.0;
END_IF
rL := fS32(udiEnc) * rEncStep;
rWinL := rWinL + rDL;
rWinT := rWinT + rDt;
IF rWinT >= 0.5 THEN
    rV := rWinL / rWinT * 60.0;
    rWinL := 0.0;
    rWinT := 0.0;
END_IF

// =====================================================================
// 5. Радиусы навоев (ТЗ п. 4.3): только шаги 5–6, вперёд
// =====================================================================
IF ((udiStep = 5) OR (udiStep = 6)) AND (rT >= 0.3 * rS) AND (rV >= 0.5 * rV1s) AND xOkA1 AND xOkA2 THEN
    IF rDL > 0.0 THEN
        rRwL := rRwL + rDL;
    END_IF
    rPhi1 := rPhi1 + 6.2831853 / (60.0 * rIred) * UDINT_TO_REAL(udiA1Rpm) * rDt;
    rPhi2 := rPhi2 + 6.2831853 / (60.0 * rIred) * UDINT_TO_REAL(udiA2Rpm) * rDt;
    IF xRvdOk THEN
        rTmp := rLwin;
    ELSE
        rTmp := rLwin1;
    END_IF
    IF rRwL >= rTmp THEN
        IF rPhi1 > 0.001 THEN
            rRnew := rRwL / rPhi1;
            rRvsh := fLim(rRnew, rRvsh - rDRmax, rRvsh + rDRmax);
            rRvsh := fLim(rRvsh, rRmin, rRmax);
        END_IF
        IF rPhi2 > 0.001 THEN
            rRnew := rRwL / rPhi2;
            IF xRvdOk THEN
                rRvd := fLim(rRnew, rRvd - rDRmax, rRvd + rDRmax);
            ELSE
                rRvd := rRnew;      // первое измерение — без ограничения шага
                xRvdOk := TRUE;
            END_IF
            rRvd := fLim(rRvd, rRmin, rRmax);
        END_IF
        rRwL := 0.0;
        rPhi1 := 0.0;
        rPhi2 := 0.0;
    END_IF
ELSE
    rRwL := 0.0;
    rPhi1 := 0.0;
    rPhi2 := 0.0;
END_IF

// =====================================================================
// 6. Целевая скорость: V(N), предел F0.11, первичный старт
// =====================================================================
IF udiNn >= 1 THEN
    rVn := aV[udiNn];
ELSE
    rVn := 0.0;
END_IF
rVmax1 := rF011A1 / 50.0 * 6.2831853 * rRvsh * rN2A1 / rKA1;
rVmax2 := 0.9 * rF011A2 / 50.0 * 6.2831853 * rRvd * rN2A2 / rKA2;   // запас на Δv
IF rVn > rVmax1 THEN
    rVn := rVmax1;
END_IF
IF rVn > rVmax2 THEN
    rVn := rVmax2;
END_IF
IF (rL < rLizm) AND (rVn > rV1s) THEN
    rVn := rV1s;
END_IF

// =====================================================================
// 7. Действующая уставка S_д (ТЗ п. 6.1)
// =====================================================================
udiWarn := 0;
IF (udiStep = 3) OR (udiStep = 5) OR (udiStep = 6) OR (udiStep = 7) THEN
    rTmp := 1.0 / (1.0 - ABS(rSb));
    IF rTmp > 1.0 + rB THEN
        rTmp := 1.0 + rB;
        udiWarn := udiWarn + 1;
    END_IF
    rSd := rS * rTmp;
ELSIF udiStep <> 9 THEN
    rSd := rS;
END_IF

// =====================================================================
// 8. Защиты (ТЗ п. 9)
// =====================================================================
xErrA1 := xOkA1 AND ((udiA1Err <> 0) OR (((udiA1Stat / 4) MOD 2) = 1));
xErrA2 := xOkA2 AND ((udiA2Err <> 0) OR (((udiA2Stat / 4) MOD 2) = 1));

IF xFresh THEN
    rTmp := rKover * rSd;
    IF rSd + rDTover > rTmp THEN
        rTmp := rSd + rDTover;
    END_IF
    IF ((udiStep >= 1) AND (udiStep <= 7)) OR (udiStep = 11) OR (udiStep = 12) THEN
        IF rT > rTmp THEN
            udiOverCnt := udiOverCnt + 1;
        ELSE
            udiOverCnt := 0;
        END_IF
    ELSE
        udiOverCnt := 0;
    END_IF
    IF ((udiStep = 3) OR (udiStep = 5) OR (udiStep = 6)) AND (rT < rKobr * rSd) THEN
        udiBrkCnt := udiBrkCnt + 1;
    ELSE
        udiBrkCnt := 0;
    END_IF
END_IF

udiNew := 0;
xNewB := FALSE;
IF (udiStep <> 9) AND (udiStep <> 10) THEN
    IF (udiStep <> 0) AND ((rT > rTabs) OR (rTl > rTside) OR (rTp > rTside)) THEN
        udiNew := 2;
        xNewB := TRUE;
    ELSIF (rTon > rTlink) AND NOT xOkA1 THEN
        udiNew := 8;
        xNewB := TRUE;
    ELSIF (rTon > rTlink) AND NOT xOkA2 THEN
        udiNew := 9;
        xNewB := TRUE;
    ELSIF xErrA1 THEN
        udiNew := 10;
        xNewB := TRUE;
    ELSIF xErrA2 THEN
        udiNew := 11;
        xNewB := TRUE;
    ELSIF udiOverCnt >= 2 THEN
        udiNew := 1;
    ELSIF udiBrkCnt >= 2 THEN
        udiNew := 3;
    ELSIF (rTon > rTlink) AND NOT xOkVes THEN
        udiNew := 5;
    ELSIF (rTon > rTlink) AND NOT xOkEnc THEN
        udiNew := 6;
    ELSIF (rVesStale > rTvesStale) AND (rT > rTmin) AND
          ((udiStep = 2) OR (udiStep = 3) OR (udiStep = 11) OR (udiStep = 12) OR
           ((udiStep >= 5) AND (udiStep <= 8))) THEN
        udiNew := 7;
    ELSIF (rEncStill > rTencStill) AND (rT >= 0.3 * rS) AND (rVref > 0.5 * rV1s) AND
          ((udiStep = 3) OR ((udiStep >= 5) AND (udiStep <= 7))) THEN
        udiNew := 12;
    ELSIF rTsinceStart > rTnatyag THEN
        udiNew := 4;
    END_IF
ELSIF udiStep = 9 THEN
    // в 9А абсолютный перенатяг, отказ ПЧ или связи с ним — сразу 9Б
    IF (rT > rTabs) OR (rTl > rTside) OR (rTp > rTside) THEN
        udiNew := 2;
        xNewB := TRUE;
    ELSIF ((rTon > rTlink) AND (NOT xOkA1 OR NOT xOkA2)) OR xErrA1 OR xErrA2 THEN
        IF NOT xOkA1 THEN
            udiNew := 8;
        ELSIF NOT xOkA2 THEN
            udiNew := 9;
        ELSIF xErrA1 THEN
            udiNew := 10;
        ELSE
            udiNew := 11;
        END_IF
        xNewB := TRUE;
    END_IF
END_IF

IF udiNew <> 0 THEN
    IF udiStep <> 9 THEN
        udiFrom := udiStep;
    END_IF
    // прерванная отмотка: L_град уменьшается на отмотанное, не ниже 0
    IF udiStep = 3 THEN
        rLgrad := rLgrad - rUnw;
        IF rLgrad < 0.0 THEN
            rLgrad := 0.0;
        END_IF
    END_IF
    udiAlarm := udiNew;
    xOverMode := (udiNew = 1);
    rTsinceStart := 0.0;
    udiOverCnt := 0;
    udiBrkCnt := 0;
    IF xNewB THEN
        udiStep := 10;
    ELSE
        udiStep := 9;
    END_IF
END_IF

// L_град: намотка вперёд при ослабленной нити (ТЗ п. 7)
IF ((udiStep >= 5) AND (udiStep <= 7) AND NOT xBack) OR (udiStep = 9) OR (udiStep = 10) THEN
    IF (rDL > 0.0) AND (rT < 0.9 * rSd) AND NOT xDLcounted THEN
        rLgrad := rLgrad + rDL;
    END_IF
END_IF

// =====================================================================
// 9. Автомат (ТЗ п. 7)
// =====================================================================
xEntry := udiStep <> udiStepLast;
IF xEntry THEN
    udiStepLast := udiStep;
    rTstep := 0.0;
ELSE
    rTstep := rTstep + rDt;
END_IF
IF (udiStep = 1) OR (udiStep = 2) OR (udiStep = 4) OR (udiStep = 11) OR (udiStep = 12) THEN
    rTsinceStart := rTsinceStart + rDt;     // в шаге 3 таймаут стоит (ТЗ п. 7)
END_IF

udiC1 := 3;
udiC2 := 3;
rV1 := 0.0;
rV2 := 0.0;
xDrive := FALSE;
udiDvMode := 0;

CASE udiStep OF
0:  // ---------------- СТОП ----------------
    IF xEntry THEN
        rVref := 0.0;
        rIotm := 0.0;
        rTsinceStart := 0.0;
        xSave := TRUE;
    END_IF
    IF xRstLEdge THEN
        // «Сброс метров» = новый навой
        rEncRstT := 1.0;
        rRvsh := 0.075;
        rTmp := UDINT_TO_REAL(udiDvd0);
        IF rTmp < 100.0 THEN
            rTmp := rDvd0Def;
        END_IF
        rRvd := fLim(rTmp / 2000.0, rRmin, rRmax);
        xRvdOk := FALSE;
        rIrab := 0.0;
        rLgrad := 0.0;
        rSs := 0.0;
        rMsL := 0.0;
        rMsT := 0.0;
        rMsTl := 0.0;
        rMsTp := 0.0;
        xSave := TRUE;
    ELSIF xStartEdge AND xStopNc AND (udiN >= 1) AND (udiS > 0) AND (rEncRstT <= 0.0) THEN
        rTsinceStart := 0.0;
        xUnwDone := FALSE;
        IF rL >= rLzap THEN
            udiStep := 1;
        ELSE
            udiStep := 11;
        END_IF
    ELSIF xRevEdge AND xStopNc AND (rL > rLzap) AND (rEncRstT <= 0.0) THEN
        udiStep := 8;
    END_IF

1:  // ---------------- Выбор провиса: А1 держит 0, А2 назад ----------------
    udiC1 := 1;
    udiC2 := 2;
    rV2 := rVvyb;
    rTmp := 0.05 * rS;
    IF rTmp < rTvybMin THEN
        rTmp := rTvybMin;
    END_IF
    IF xStopReq THEN
        udiStep := 0;
    ELSIF rT >= rTmp THEN
        udiStep := 2;
    END_IF

2:  // ---------------- Натяг: А2 назад ∝ (S − T) ----------------
    udiC1 := 1;
    udiC2 := 2;
    rV2 := fLim(rVvyb * (rS - rT) / rS, rVpolz, rVvyb);
    IF xStopReq THEN
        udiStep := 0;
    ELSIF rT >= rKnatyag * rS THEN
        IF xUnwDone THEN
            udiStep := 4;
        ELSE
            rLotm := rLgrad;
            IF rLotm < rLmin THEN
                rLotm := rLmin;
            END_IF
            IF rLotm > rL - rLzap THEN
                rLotm := rL - rLzap;
            END_IF
            IF rLotm <= 0.0 THEN
                xUnwDone := TRUE;
                udiStep := 4;
            ELSE
                udiStep := 3;
            END_IF
        END_IF
    END_IF

3:  // ---------------- Отмотка: А2 наматывает назад V1, А1 отдаёт + PI (I_отм) ----------------
    IF xEntry THEN
        rVref := 0.0;
        rUnw := 0.0;
        rIotm := 0.0;
        rDv := 0.0;
        rDvCmd := 0.0;
        xBack := TRUE;
        rAup := rV1s / rTtorm;
        rAdn := rAup;
    END_IF
    IF rDL < 0.0 THEN
        rUnw := rUnw - rDL;
    END_IF
    IF rUnw >= rLotm THEN
        rVtgt := 0.0;
    ELSE
        rVtgt := rV1s;
    END_IF
    xDrive := TRUE;
    // в конце отмотки ниже V_полз — без PI, как в шаге 7
    IF (rUnw >= rLotm) AND (rVref < rVpolz) THEN
        udiDvMode := 4;
    ELSE
        udiDvMode := 1;
    END_IF
    IF xStopReq THEN
        rLgrad := rLgrad - rUnw;
        IF rLgrad < 0.0 THEN
            rLgrad := 0.0;
        END_IF
        udiStep := 7;
    ELSIF (rUnw >= rLotm) AND (rVref <= 0.0) THEN
        rLgrad := 0.0;
        rIotm := 0.0;
        xUnwDone := TRUE;
        udiStep := 4;
    END_IF

11: // ---------------- 1П. Натяг вперёд: А1 вперёд ∝ (S − T), А2 держит 0 ----------------
    udiC1 := 1;
    udiC2 := 1;
    rV1 := fLim(rVvyb * (rS - rT) / rS, rVpolz, rVvyb);
    IF xStopReq THEN
        udiStep := 0;
    ELSIF rT >= rKnatyag * rS THEN
        udiStep := 4;
    END_IF

4:  // ---------------- Выдержка: оба держат 0, PI выключен ----------------
    udiC1 := 1;
    udiC2 := 1;
    rVref := 0.0;
    IF xStopReq THEN
        udiStep := 0;
    ELSIF rTstep >= rTvyd THEN
        IF rT > rKvydHi * rS THEN
            udiStep := 12;
        ELSIF rT < rKvydLo * rS THEN
            IF rL >= rLzap THEN
                udiStep := 2;
            ELSE
                udiStep := 11;
            END_IF
        ELSE
            udiStep := 5;
        END_IF
    END_IF

12: // ---------------- 4О. Ослабление: А2 вперёд V_полз ----------------
    udiC1 := 1;
    udiC2 := 1;
    rV2 := rVpolz;
    IF xStopReq THEN
        udiStep := 0;
    ELSIF rT <= rS THEN
        udiStep := 4;
    END_IF

5:  // ---------------- Разгон ----------------
    IF xEntry THEN
        xBack := FALSE;
        rVref := 0.0;
        rDv := 0.0;
        rDvCmd := 0.0;
    END_IF
    rVtgt := rVn;
    rAup := rVn / rTrazg;
    IF rAup < 0.05 THEN
        rAup := 0.05;
    END_IF
    rAdn := rAup;
    xDrive := TRUE;
    udiDvMode := 1;
    IF xStopReq THEN
        udiStep := 7;
    ELSIF rVref >= rVtgt - 0.001 THEN
        udiStep := 6;
    END_IF

6:  // ---------------- Работа: смена N — через рампу ----------------
    rVtgt := rVn;
    rAup := aV[9] / rTrazg;
    rAdn := rAup;
    xDrive := TRUE;
    udiDvMode := 1;
    IF xStopReq THEN
        udiStep := 7;
    END_IF

7:  // ---------------- Торможение (вперёд или, из шага 3, назад) ----------------
    IF xEntry THEN
        rAdn := rVref / rTtorm;
        IF rAdn < 0.1 THEN
            rAdn := 0.1;
        END_IF
    END_IF
    rVtgt := 0.0;
    xDrive := TRUE;
    IF rVref >= rVpolz THEN
        udiDvMode := 1;
    ELSE
        udiDvMode := 4;
    END_IF
    IF rVref <= 0.0 THEN
        udiStep := 0;
    END_IF

8:  // ---------------- Назад: А2 наматывает V1, А1 отдаёт по радиусам ----------------
    IF xEntry THEN
        xBack := TRUE;
        rVref := 0.0;
        xStopping := FALSE;
        rAup := rV1s / rTtorm;
        rAdn := rAup;
    END_IF
    IF (NOT xRev) OR (NOT xStopNc) OR (rL <= rLzap) OR (rT > 0.3 * rS) THEN
        xStopping := TRUE;      // синхронный останов по рампе, без аварии
    END_IF
    IF xStopping THEN
        rVtgt := 0.0;
    ELSE
        rVtgt := rV1s;
    END_IF
    // при T > 0,1·S отдающий (А1) быстрее, до +5 % при 0,3·S
    rDv := rVref * 0.05 * fLim((rT - 0.1 * rS) / (0.2 * rS), 0.0, 1.0);
    rDvCmd := rDv;
    xDrive := TRUE;
    udiDvMode := 3;
    IF xStopping AND (rVref <= 0.0) THEN
        udiStep := 0;
    END_IF

9:  // ---------------- 9А. Синхронный останов с фиксацией ----------------
    IF xEntry THEN
        xStopped := FALSE;
        xResetting := FALSE;
        IF (udiFrom = 3) OR ((udiFrom >= 5) AND (udiFrom <= 8)) THEN
            rAdn := rVref / rTavar;
            IF rAdn < 0.1 THEN
                rAdn := 0.1;
            END_IF
        ELSE
            rVref := 0.0;   // из медленных шагов — сразу «стоп»
        END_IF
    END_IF
    rVtgt := 0.0;
    IF NOT xStopped THEN
        IF rVref > 0.0 THEN
            xDrive := TRUE;
            udiDvMode := 2;
        ELSE
            xStopped := TRUE;
            rDv := 0.0;
            rDvCmd := 0.0;
        END_IF
    END_IF

10: // ---------------- 9Б. Стоп сразу ----------------
    IF xEntry THEN
        rVref := 0.0;
        rDv := 0.0;
        rDvCmd := 0.0;
        xStopped := TRUE;
        xResetting := FALSE;
    END_IF

ELSE
    udiStep := 0;
END_CASE

// смена шага: окно аварии 7 начинается заново (весы с мёртвой зоной могли стоять в шагах 0, 1, 4)
IF udiStep <> udiStepLast THEN
    rVesStale := 0.0;
END_IF

// «Сброс аварии»: команда 5 держится t_сбр, затем 3; ошибка ПЧ осталась — авария остаётся
IF ((udiStep = 9) OR (udiStep = 10)) AND xStopped THEN
    IF xRstAEdge AND NOT xResetting THEN
        xResetting := TRUE;
        rTrst := 0.0;
    END_IF
    IF xResetting THEN
        rTrst := rTrst + rDt;
        IF rTrst < rTsbr THEN
            udiC1 := 5;
            udiC2 := 5;
        ELSIF rTrst >= rTsbr + 0.5 THEN
            xResetting := FALSE;
            IF NOT xErrA1 AND NOT xErrA2 THEN
                udiAlarm := 0;
                udiOverCnt := 0;
                udiBrkCnt := 0;
                udiStep := 0;
            END_IF
        END_IF
    END_IF
END_IF

// =====================================================================
// 10. Регулятор натяжения (ТЗ п. 6.2)
// =====================================================================
IF xBack THEN
    rI0 := rIotm;
ELSE
    rI0 := rIrab;
END_IF
rLim := rDvK * rVref;
IF rL < rLizm THEN
    rLim := 0.5 * rVref;
END_IF
IF rLim < rDvMin THEN
    rLim := rDvMin;
END_IF
rTreg := rTl;
IF rTp < rTreg THEN
    rTreg := rTp;
END_IF
rTreg := 2.0 * rTreg;
IF rT / (1.0 + rB) > rTreg THEN
    rTreg := rT / (1.0 + rB);
END_IF
rE := rTreg - rS;

CASE udiDvMode OF
1:  // PI — только по свежему отсчёту
    IF xFresh THEN
        IF ABS(rE) > rDb * rS THEN
            rInew := rI0 + rKi * rE * rVesPer;
            rU := rKp * rE + rInew;
            // анти-windup: не интегрировать при насыщении в ту же сторону
            IF NOT (((rU > rLim) AND (rE > 0.0)) OR ((rU < -rLim) AND (rE < 0.0))) THEN
                rI0 := fLim(rInew, -rImax, rImax);
            END_IF
        END_IF
        rDvCmd := fLim(rKp * rE + rI0, -rLim, rLim);
        IF rDvCmd < -rVref THEN
            rDvCmd := -rVref;
        END_IF
        IF xBack THEN
            rIotm := rI0;
        ELSE
            rIrab := rI0;
        END_IF
    END_IF
2:  // 9А: Δv заморожен; при перенатяге — только на ослабление; у V_полз — к нулю
    IF rVref < rVpolz THEN
        rDvCmd := 0.0;
    ELSIF xOverMode AND xFresh THEN
        rU := fLim(rKp * rE + rI0, -rLim, rLim);
        IF rU > rDvCmd THEN
            rDvCmd := rU;
        END_IF
    END_IF
3:  // шаг 8: Δv задан в автомате
    rDvCmd := rDv;
4:  // торможение ниже V_полз
    rDvCmd := 0.0;
ELSE
    rDvCmd := 0.0;
    rDv := 0.0;
END_CASE
IF (udiDvMode = 1) OR (udiDvMode = 2) OR (udiDvMode = 4) THEN
    rTmp := rDvRate * rDt;
    IF rDv < rDvCmd - rTmp THEN
        rDv := rDv + rTmp;
    ELSIF rDv > rDvCmd + rTmp THEN
        rDv := rDv - rTmp;
    ELSE
        rDv := rDvCmd;
    END_IF
END_IF

// =====================================================================
// 11. Рампа и скорости приводов (ТЗ п. 5)
// =====================================================================
IF xDrive THEN
    IF rVref < rVtgt THEN
        rAcur := rAup;
        rVref := rVref + rAup * rDt;
        IF rVref > rVtgt THEN
            rVref := rVtgt;
        END_IF
    ELSIF rVref > rVtgt THEN
        rAcur := -rAdn;
        rVref := rVref - rAdn * rDt;
        IF rVref < rVtgt THEN
            rVref := rVtgt;
        END_IF
    ELSE
        rAcur := 0.0;
    END_IF
    IF NOT xBack THEN
        // вперёд: А1 задаёт скорость; А2 — по радиусам + Δv, поправка задержки записи −a·τ
        udiC1 := 1;
        rV1 := rVref;
        udiC2 := 1;
        rV2 := rVref - rAcur * rTau + rDv;
    ELSE
        // назад (отмотка, «Назад»): А2 наматывает, А1 отдаёт
        udiC2 := 2;
        rV2 := rVref;
        udiC1 := 2;
        rV1 := rVref + rDv;
    END_IF
ELSE
    rAcur := 0.0;
END_IF
IF rV1 < 0.0 THEN
    rV1 := 0.0;
END_IF
IF rV2 < 0.0 THEN
    rV2 := 0.0;
END_IF

udiA1Cmd := udiC1;
udiA2Cmd := udiC2;
IF udiC1 = 1 OR udiC1 = 2 THEN
    udiA1Frq := fFreq(rV1, rRvsh, rN2A1, rKA1, rF011A1);
ELSE
    udiA1Frq := 0;
END_IF
IF udiC2 = 1 OR udiC2 = 2 THEN
    udiA2Frq := fFreq(rV2, rRvd, rN2A2, rKA2, rF011A2);
ELSE
    udiA2Frq := 0;
END_IF

// =====================================================================
// 12. Предупреждения, перекос, диаграмма
// =====================================================================
IF (rT * rRvd > rMA2) OR (rT * rRvsh > rMA1) THEN
    udiWarn := udiWarn + 2;
END_IF
IF NOT xOkVes THEN
    udiWarn := udiWarn + 4;
END_IF
IF NOT xOkEnc THEN
    udiWarn := udiWarn + 8;
END_IF
IF NOT xOkA1 THEN
    udiWarn := udiWarn + 16;
END_IF
IF NOT xOkA2 THEN
    udiWarn := udiWarn + 32;
END_IF

// лампы: центр всегда; в сторону слабой стороны (s > 0 — правая тяжелее, слабая левая)
rTmp := ABS(rSs);
udiLv := 0;
IF rTmp >= rSk3 THEN
    udiLv := 3;
ELSIF rTmp >= rSk2 THEN
    udiLv := 2;
ELSIF rTmp >= rSk1 THEN
    udiLv := 1;
END_IF
udiLamps := 8;
IF rSs > 0.0 THEN
    IF udiLv >= 1 THEN udiLamps := udiLamps + 4; END_IF
    IF udiLv >= 2 THEN udiLamps := udiLamps + 2; END_IF
    IF udiLv >= 3 THEN udiLamps := udiLamps + 1; END_IF
ELSE
    IF udiLv >= 1 THEN udiLamps := udiLamps + 16; END_IF
    IF udiLv >= 2 THEN udiLamps := udiLamps + 32; END_IF
    IF udiLv >= 3 THEN udiLamps := udiLamps + 64; END_IF
END_IF

// точка диаграммы — среднее за метр намотки вперёд
IF rDL > 0.0 THEN
    rMsL := rMsL + rDL;
    rMsT := rMsT + rT * rDL;
    rMsTl := rMsTl + rTl * rDL;
    rMsTp := rMsTp + rTp * rDL;
    IF rMsL >= rLmeter THEN
        rTm := rMsT / rMsL;
        rTlm := rMsTl / rMsL;
        rTpm := rMsTp / rMsL;
        rMsL := 0.0;
        rMsT := 0.0;
        rMsTl := 0.0;
        rMsTp := 0.0;
    END_IF
END_IF

// =====================================================================
// 13. Сохранение — только при останове и «Сброс метров» (ресурс ЭСППЗУ)
// =====================================================================
IF xSave THEN
    xSave := FALSE;
    rMemRvshOut := rRvsh;
    rMemRvdOut := rRvd;
    rMemIrabOut := rIrab;
    rMemLgradOut := rLgrad;
    udiMemFlagsOut := BOOL_TO_UDINT(xRvdOk);
END_IF

// =====================================================================
// 14. Панель — раз в 0,5 с
// =====================================================================
rTpan := rTpan + rDt;
IF rTpan >= rTpanel THEN
    rTpan := 0.0;
    udiPT := fU16S(rTf);
    udiPTl := fU16S(rTlf);
    udiPTp := fU16S(rTpf);
    udiPs := fU16S(rSs * 1000.0);
    udiPLamps := udiLamps;
    udiPComp := fU16S((rSd / rS - 1.0) * 1000.0);
    udiPSd := fU16S(rSd);
    rTmp := rL * 100.0;
    IF rTmp >= 0.0 THEN
        udiPL := REAL_TO_UDINT(rTmp + 0.5);
    ELSE
        // REAL_TO_UDINT округляет вниз: −0,005…0 м даёт 0, а не перенос через 2³²
        udiTmp := REAL_TO_UDINT(0.5 - rTmp);
        IF udiTmp = 0 THEN
            udiPL := 0;
        ELSE
            udiPL := 4294967295 - udiTmp + 1;
        END_IF
    END_IF
    udiPv := fU16S(rV * 10.0);
    udiPDvsh := REAL_TO_UDINT(rRvsh * 2000.0 + 0.5);
    udiPDvd := REAL_TO_UDINT(rRvd * 2000.0 + 0.5);
    udiPStep := udiStep;
    udiPAlarm := udiAlarm;
    udiPWarn := udiWarn;
    udiPPer := REAL_TO_UDINT(rVesPerShow * 1000.0 + 0.5);
    udiPTm := fU16S(rTm);
    udiPTlm := fU16S(rTlm);
    udiPTpm := fU16S(rTpm);
END_IF

END_FUNCTION_BLOCK
