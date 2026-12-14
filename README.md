# UltimateChess Next

[Scarica le build](https://github.com/StefanoNevePsy/UltimateChess-Next/releases/latest) · [Passaggio di consegne](HANDOFF.md) · [Mappa del codice](CODEMAP.md)

Progetto Godot 4.8 standard, in italiano, separato dal client Capacitor. Avviare project.godot. Non richiede Node, server di gioco o connessione per giocare. Android usa il package com.ultimate.chess.next, con salvataggi propri (user://next.cfg). Non importa i salvataggi del client precedente.

- Armeria: nove set, quattro finiture, due ambientazioni per ciascun set. Moderno conserva i pezzi classici in entrambe le viste; per Gotico, Noce antico e Disegno disattivare la prospettiva 2.5D per rivedere i pezzi originali. La scelta si applica al tocco.
- Opzioni → Training: mostra le destinazioni anche se gli indizi normali sono spenti. Rosso e ! significano che il pezzo mosso può essere preso alla prima risposta legale (anche en passant). Non valuta scambi, sacrifici o minacce successive.
- Android segue la rotazione del dispositivo. In orizzontale i comandi affiancano la scacchiera.
- Partita locale: opzionalmente ruotare il dispositivo virtuale dopo ogni mossa da Opzioni. Le partite in corso sono salvate separatamente per modalità. L'archivio conserva le ultime 40 concluse.
- CPU: ricerca locale, quattro livelli con limite di tempo. Aiuto mostra la mossa del livello più alto. Il motore di ricerca parte dalla FEN, non conosce le ripetizioni precedenti. Il regolamento della partita conserva invece lo storico. Patta automatica alla terza ripetizione o alle 50 mosse.
- Il 2.5D usa disegno nativo CanvasItem, non modelli 3D. Gli sprite TØP sono fogli di otto fotogrammi esportati dalla versione Cinematic.
- Non include rete, Gemini, aggiornamento in-app, tutorial o profili del client web. Gli aggiornamenti della build di prova sono manuali.

## Verifiche e build

Dalla directory next, con Godot 4.8 standard e relativi template:

    godot --headless --editor --import
    godot --headless --script tests/rules_test.gd
    godot --headless --script tests/cpu_test.gd
    godot --headless --script tests/match_test.gd
    godot --headless --script tests/menus_test.gd
    godot --headless --script tests/training_test.gd
    godot --headless --script tests/worlds_test.gd
    godot --headless --export-release "Windows" D:/UltimateChessNext/UltimateChessNext.exe
    godot --headless --export-release "macOS" D:/UltimateChessNext/UltimateChessNext-macOS.zip
    godot --headless --export-release "Android" D:/UltimateChessNext/unsigned.apk

L'APK richiede firma separata con apksigner e verifica della firma. Per gli aggiornamenti della versione di prova usare lo stesso certificato locale e incrementare il codice versione Android. Non pubblicare chiavi. Il pacchetto Mac è ad hoc, non notarizzato. Gli eseguibili sono per test personali, non per distribuzione sugli store.
