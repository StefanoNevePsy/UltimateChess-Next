# Handoff · UltimateChess Next 1.6.0

La 1.6.0 (Android code 7) porta tutti i nove temi in 2.5D. Moderno usa sempre i PNG originali. Verificare anche la selezione 2D nei tre nuovi set animati.

La 1.5.0 (Android code 6) aggiunge Foresta e Neon animati con quattro nuovi panorami. Provare le varianti Radura/Acero e Pioggia/Synthwave, anche in modalità piatta.

La 1.4.0 (Android code 5) aggiunge Training, orientamento automatico e animazioni Terra di Mezzo. Verificare e2–e4 con pedone nero in d4, cambio orientamento e opzione Animazioni. La 1.3.0 (Android code 4) rinnova Home, Armeria e Opzioni, include Roma con Foro e Palatino e nuovi sprite anche in 2D e conserva il formato dei salvataggi della 1.0.0. Usare le frecce sulla home per cambiare tema e l'Armeria per le finiture. Per i test visuali provare anche due partite salvate, le viste orizzontali e le animazioni disabilitate.

## Ripartire su un altro PC

1. Accedi con un account abilitato alla repo privata. Con GitHub CLI: gh repo clone StefanoNevePsy/UltimateChess-Next. In alternativa scarica il sorgente della release.
2. Scarica [Godot 4.8 standard](https://godotengine.org/download/archive/4.8-stable/) per il sistema operativo del nuovo PC, non la versione .NET. Per giocare bastano invece i binari in Releases.
3. Importa project.godot, attendi la prima importazione e premi F5. Non servono npm, Capacitor, chiavi API o una connessione al server.
4. Consulta [CODEMAP.md](CODEMAP.md). Esegui i test del [README](README.md) dalla radice. I test usano l'eseguibile Godot, non il gioco esportato. Se il comando godot non è nel PATH usa il percorso assoluto dell'editor console.
5. Per esportare installa solo i template 4.8.stable necessari. [Android](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) richiede anche Java e Android SDK. Configurazione provata su Windows: JDK 21, piattaforma 36, Build Tools 36.1.0, platform-tools e cmdline-tools/latest. La cartella output deve esistere. I percorsi di esempio del README sono sostituibili.
6. macOS: esportare ZIP, non copiare direttamente una .app da Windows. Testare su hardware Apple. Prima della distribuzione esterna servono firma Developer ID, notarizzazione e una verifica dei diritti degli asset.

## Decisioni e limiti

Android è la piattaforma prioritaria, Windows e macOS secondarie. Due modalità offline: CPU e due giocatori sullo stesso dispositivo. Interfaccia italiana. Nessun backend. Il progetto Capacitor e la sua repo di sole release restano separati. La firma è quella di test usata sul PC di sviluppo: per aggiornare in-place conservare privatamente il keystore originale; la chiave non è nel clone. Non inviare keystore o credenziali su GitHub. I dati sono locali, non si sincronizzano fra dispositivi.

Questa è una prima versione nativa giocabile, non una replica di tutte le funzioni del client precedente. Vedi README per le esclusioni. Non aggiungere multiplayer online senza nuova richiesta. Mantenere i personaggi esistenti: il re giallo è il Torchbearer. Dare priorità a latenza e leggibilità rispetto ad altri effetti. Nessun modello 3D da ricostruire.

## Prossimi controlli

- Misurare avvio a freddo, frame time e batteria su Android fisico, con e senza animazioni. Sul primo emulatore sono comparsi errori di compilazione degli shader GLES3 3D: la partita 2D era utilizzabile. Il viewport 3D è ora disabilitato e i limiti impostati più bassi.
- Verificare su Mac Intel e Apple Silicon. Windows non permette un collaudo di Gatekeeper.
- Provare gesture di sistema, tacche, ripresa dopo sospensione e partite molto lunghe. Valutare accessibilità e resa su tablet.
- Se si estende il progetto: separare salvataggi e UI da main.gd; introdurre test di regressione per l'archivio e migrazioni prima di cambiare il formato dei dati.
- Release successive: incrementare version/code e version/name Android, versione Mac, rieseguire import e test, esportare, firmare e verificare APK, caricare le tre build su un nuovo tag. Non sostituire i file nei tag esistenti.
