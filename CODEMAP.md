# Mappa del codice

La radice della repo è la radice Godot (res://). I controlli nascono a runtime: la scena nell'editor è volutamente minimale.

| Se vuoi cambiare… | Parti da | Responsabilità |
| --- | --- | --- |
| Avvio e piattaforme | [project.godot](project.godot), [export_presets.cfg](export_presets.cfg) | Canvas 2D, orientamento, renderer Compatibility, package e target |
| Schermata iniziale | [main.tscn](main.tscn) → [main.gd](main.gd) | _ready, _home, _warm_assets, _layout, _resize |
| Scenografia dei menu | [ui/showcase.gd](ui/showcase.gd) | PALETTES, _draw e _scenery per i nove temi. La home e l'Armeria usano lo stesso componente. |
| Controlli e audio | main.gd | _style, _button, _sheet, _feedback, _settings |
| Armeria | main.gd | THEMES, NAMES, FINISH, _equip, _finish, _apply_style |
| Partita | main.gd | _start, _match_ui, _attempt, _play, _refresh, _undo, _rotate |
| Archivio | main.gd | _save, _restore, _resume, _archive, _open_record, _step, _pgn |
| Geometria e input | [board.gd](board.gd) | _point e square_at devono restare inverse, anche con flip e prospettiva. _gui_input → _button / _move |
| Rendering | board.gd | _draw per il piano, _actors sul Control in primo piano. _draw_actor, _halo, _cue. _process limita i ridisegni idle |
| Legalità | [rules.gd](rules.gd) | Rules.new(fen), legal, play, in_check, result, fen. Indici da a1=0 a h8=63; bianchi positivi. push/pop non validano: solo per mosse legali |
| Avversario e suggerimenti | [cpu.gd](cpu.gd) e main.gd::_think | choose(fen, level) su Thread separato. Livelli 0–3. Il contatore ticket scarta risposte obsolete |
| Test | [tests/](tests/) | Perft e casi speciali, scelte CPU, partita e persistenza |

## Flusso di una mossa

1. Il renderer segnala attempted(from,to) con caselle algebriche, es. e2 ed e4.
2. _attempt gestisce la promozione. _play passa una stringa UCI a Rules.play; il valore restituito è SAN, vuoto in caso di rifiuto.
3. Il modello autorevole è main.game. Il renderer riceve una FEN e l'ultima mossa, non modifica lo storico. Il replay ricostruisce una posizione secondaria.
4. _save aggiorna user://next.cfg; sezioni settings, local, cpu, archive. _refresh aggiorna la vista e, se necessario, attiva la CPU. Le operazioni UI restano sul thread principale.

- Training: rules.gd → risks_from e captured_square; board.gd memorizza le case per pezzo fino alla prossima FEN. tests/training_test.gd verifica anche inchiodatura e presa al varco.

## Asset

- Gotico, Noce antico, Disegno: tests/bake_folios.gd genera 36 strisce da otto fotogrammi. Board.animated_set distingue le texture statiche dagli sprite, indipendentemente da Board.SCENES. Moderno non usa mai sprite. Board.ATLASES contiene quattro panorami per file in ordine di lettura. [Sorgenti grafiche](tests/art/FOLIOS.md).

- Foresta e Neon: tests/bake_wild.gd genera 24 strisce 1024×128 da tests/art/trees.png e bots.png. Board.vista suddivide scenes/horizons.webp in quattro quadranti. tests/worlds_test.gd verifica le coordinate con entrambi gli orientamenti della scacchiera, in 2D e 2.5D. [Grafica](tests/art/WILD.md).

- sprites/lotr/*.png: otto frame, altezza 180, larghezza proporzionale. Rigenerare solo in sviluppo: godot --headless --script tests/bake_lotr.gd poi reimportare.

- ui/art.gd: StyleBoxTexture per copertine e pulsanti di Roma, Terra di Mezzo e TØP. Le regioni in pixel dipendono da covers.webp e bars.webp. Campioni dei materiali creati una volta e riusati. [Provenienza](tests/art/MENU.md).
- tests/menus_test.gd: verifica per tutti i temi i sei interruttori e l'apertura dei menu.

- pieces/<tema>/{w,b}{k,q,r,b,n,p}.png: immagini della versione Cinematic, già convertite in PNG. Un set per ciascuna chiave di THEMES.
- sprites/*.png: strisce TØP 384×48, otto frame da 48×48 per pezzo; campionamento nearest. I file sono pronti, non occorre il vecchio progetto per rigenerarli in build.
- sprites/roman/*.png: dodici strisce da 8 celle 128×128; vedi [sorgenti e rigenerazione](tests/art/ROMA.md). Board.art_path seleziona il set in partita e nei menu.
- scenes/{lotr,forge,top,trench,forum,palatine}.webp: panorami quadrati, orizzonte nella fascia superiore. Per aggiungerne uno aggiornare Board.SCENES, Board.PAIRS e Showcase.PALETTES.
- I .uid e .import versionati vanno mantenuti. .godot/ è una cache locale ricostruibile.
- ui/: icone Lucide, font Barlow Condensed e Cinzel con relative licenze. I caratteri sono caricati in locale. Per estendere il selettore aggiornare anche EMBLEMS in main.gd.
