# Vágólap APP

Egyszerű, Windowsra készült vágólap-előzmény alkalmazás. A vágólapra másolt szövegeket egy sötét, lebegő panelen jeleníti meg, ahonnan egy kattintással újra kimásolhatók.

![A Vágólap APP ablaka](./Va%CC%81go%CC%81lap%20APP%20screenshot.png)

## Funkciók

- A vágólap szöveges tartalmának figyelése és megjelenítése.
- Legfeljebb 50 elem tárolása; a legújabb elem kerül a lista elejére.
- Az ismétlődő elemek kiszűrése.
- Listaelemre kattintva a szöveg visszamásolása a vágólapra.
- Listaelem törlése a jobb oldalán található kuka ikonra kattintva.
- Hosszú szöveg megtekintése az elem fölé húzott egérmutatóval.
- Az ablak áthelyezése a címsor húzásával, illetve minimalizálása vagy bezárása a bal felső gombokkal.

## Követelmények

- Windows
- Windows PowerShell

Az alkalmazás egyetlen `.bat` fájlból indul, külön telepítés vagy külső csomag nem szükséges.

## Indítás

1. Töltsd le vagy klónozd ezt a mappát.
2. Indítsd el dupla kattintással a [`Vágólap APP.bat`](./Va%CC%81go%CC%81lap%20APP.bat) fájlt.
3. Másolj szöveget a vágólapra; az alkalmazás rövid időn belül megjeleníti a panelen.

## Beállítások

A panel mérete és a megőrzött elemek maximális száma a `.bat` fájl PowerShell-részében, a `Beállítások` szakaszban módosítható:

```powershell
$MaxItems = 50
$WinWidth = 300
$WinHeight = 500
```

Módosítsd az értékeket, majd indítsd újra az alkalmazást.

## Működés és adatvédelem

- Az alkalmazás csak szöveges vágólaptartalmat kezel; képeket és más nem szöveges adatokat nem vesz fel.
- Az előzménylista az alkalmazás futása alatt, a memóriában tárolódik. Bezáráskor törlődik, fájlba vagy online szolgáltatásba nem mentődik.
- A vágólapot körülbelül 400 ezredmásodpercenként ellenőrzi.
- Üres vagy csak szóközöket tartalmazó szöveg nem kerül a listába.

> **Adatvédelmi megjegyzés:** A vágólapra másolt érzékeny szöveg — például jelszó vagy személyes adat — az alkalmazás futása közben megjelenhet az előzménylistában.
