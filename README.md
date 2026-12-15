# LearnCards

App iOS nativa (iPhone, iOS 17+) per memorizzare vocaboli tedeschi. L'interfaccia è in inglese, e in inglese sono anche le traduzioni, i temi, le categorie, le note sui verbi e i messaggi del coach.

- Fotografi una pagina di esercizi: un modello vision su OpenRouter estrae le parole, ognuna con una emoji per l'associazione visiva e un **tema** (Food, Home, Travel…). Il modello riusa i temi che hai già e ne crea di nuovi solo quando serve.
- Prima di salvare rivedi le parole: puoi correggerle, cambiare tema (anche a più parole insieme) e vedere i duplicati.
- **Estrazioni in parallelo**: dopo la foto la fotocamera si chiude subito e puoi scattarne o sceglierne un'altra mentre la prima è in corso. Nella scheda Add ogni estrazione ha la sua riga (miniatura della foto, tipo, passaggio in corso come «Conjugating 3 new verbs…», secondi trascorsi) con una **barra di avanzamento stimata** (il modello non comunica l'avanzamento: ogni passaggio riempie la sua parte, rallentando verso la fine, e la barra si completa quando arriva la risposta). Con **Phrases** le estrazioni di frasi, parole e verbi della stessa foto sono righe separate. Una che fallisce mostra l'errore e **Try again** (riusa la stessa foto, senza riscattarla); una in corso si può fermare con **Stop**. Le revisioni si aprono una alla volta man mano che le estrazioni finiscono (aspettano se la fotocamera è aperta o sei in un'altra scheda; il badge sulla scheda Add conta quelle in corso e da rivedere) e ogni riga riporta cosa è stato trovato e salvato. **Clear finished** pulisce l'elenco.
- Il vocabolario, raggruppato per tema, cresce nel tempo e resta solo sul telefono (SwiftData, nessun server).
- Ti alleni in tre aree, ciascuna con un calendario di ripasso separato (SM-2), filtrando per i temi che scegli:

| Area | Domanda | Risposta | Esercizi |
|---|---|---|---|
| Traduzione | table 🪑 | Tisch | scelta multipla, scrivi EN → DE, scrivi DE → EN, pronuncia |
| Articolo | Tisch | der Tisch / ein Tisch | scelta multipla (maskulin/feminin/neutral), scrivi, pronuncia |
| Plurale | der Tisch | die Tische | scelta multipla, scrivi, pronuncia |

- **Percorso** (scheda Study), pensato per un vocabolario che cresce:
  - **Continue your path**: una lezione sul tema in focus (quello importato più di recente, oppure il più debole), seguita da un **Bonus** che mescola tutto quello che hai già visto in ogni tema e area.
  - **Mappa dei temi**: per ogni tema una stella per area (Traduzione, Articolo, Plurale), accesa all'80%. Dentro il tema ogni tipo di esercizio (scelta multipla, scrittura, pronuncia…) ha la sua percentuale e quella dell'area è la loro media. Ogni risposta giusta conta, anche negli allenamenti extra: una vale metà parola, due di fila la parola intera, un errore la fa ripartire, più il badge "+N nuove". Nessun tema è bloccato e le parole aggiunte non azzerano i progressi. Il menu accanto a «Themes» ordina i temi: prima quelli con parole nuove (predefinito), A–Z, **ultimo aggiornamento** (il tema con la parola aggiunta o modificata più di recente in cima) o **numero di parole**; la stessa scelta vale anche nella scheda Vocabulary.
  - Ogni parola passa da scelta multipla a scrittura a pronuncia man mano che la impari; un errore la riporta alla scelta multipla.
  - **Free practice** per scegliere a mano area, temi e tipo di esercizio.
  - **Word sets**: un pulsante crea un set casuale di 10, 20 o 30 parole, pescate da tutto il vocabolario preferendo quelle nuove o poco sapute. Il set poi resta fisso e si allena come un tema (aree, esercizi, percentuali, stelle); i set si possono rinominare o eliminare e sono inclusi nel backup.
    Un set si può creare anche nella revisione di un import di **Words** («Also create a word set»): entrano tutte le parole estratte (i doppioni con i loro progressi), con l'icona a pila se ne esclude qualcuna; nel vocabolario si salvano comunque solo le parole selezionate.
  - Ogni sessione (parole, frasi, verbi) prende prima i ripassi in scadenza, poi al massimo 4 novità, poi gli elementi più deboli nell'esercizio scelto, a rotazione: quelli già al 100% in quell'esercizio tornano solo quando non c'è altro. Una risposta sbagliata ritorna qualche domanda dopo, al massimo due volte per sessione.
- **Compound words** (scheda Study → More practice): le parole composte (Küche + Tür → die Küchentür) sono normali parole del vocabolario, nel tema "Compound words", che conoscono le loro parti. Nell'import il modello scompone i sostantivi composti, **risolve gli esercizi di abbinamento** (parola + parola, colonne da collegare) e aggiunge anche le parti come parole; nella revisione ogni parte mostra se è collegata (nel vocabolario o selezionata). Le parti si modificano anche a mano dalla scheda della parola. Giochi, ognuno con la sua percentuale:
  - **Match the pairs**: fino a 5 composte per round, prime parti a sinistra e seconde a destra da collegare;
  - **Complete the word**: «Küche + ___», 4 opzioni;
  - **Build from meaning**: dall'inglese, tocca le parti nell'ordine giusto tra 6–8 tasselli;
  - **Type the compound**: scrivi la parola con l'articolo (viene dall'ultima parte).

  «Automatico» va da abbinare/completare a comporre e scrivere; le composte entrano anche negli esercizi di traduzione, articolo e plurale, nel **Bonus** (un round di abbinamento con le composte più deboli, o due domande singole) e nella **lezione del giorno** (anche quella del coach, con il tipo «compounds»).

  Nella scheda di una parola, la sezione **Parts** suggerisce le parole del vocabolario mentre scrivi (si scelgono da un elenco a tendina) e il pulsante **Suggest parts** fa l'associazione da solo: prima cerca la divisione tra le tue parole (gestendo le lettere di collegamento -s-, -n-, -er-… e radici come Schreib- da schreiben), poi, se non la trova, chiede a OpenRouter.
- **Numeri** (scheda Study), su 4 livelli (0–20, 21–100, 101–1.000, fino a 1.000.000):
  - ascolta e scegli tra 4 opzioni ingannevoli (21 ↔ 12, 13 ↔ 30, ±1, ±10);
  - ascolta e scrivi le cifre (con riascolto lento);
  - leggi le cifre e scrivi il numero a lettere (*siebenundvierzig*; vale anche *hundert*/*einhundert*, *ss* per *ß*);
  - leggi le cifre e pronuncia il numero.

  Ogni esercizio ha la percentuale delle risposte giuste sulle ultime 20, i numeri sbagliati tornano più spesso e 3 domande sui numeri entrano in ogni Bonus.
- **Che ore sono?** (scheda Study → More practice): l'ora in tedesco, in tutti e due i modi, ufficiale (*fünfzehn Uhr zwanzig*, orari e radio) e quotidiano sul quadrante (*Viertel nach drei*, *halb vier*, *fünf vor halb vier*). Quattro livelli (ore e mezze ore, quarti, ogni 5 minuti, qualsiasi minuto), esercizi su orologio disegnato, ascolto, scrittura e pronuncia, ognuno con la sua percentuale sulle ultime 20 risposte (inclusa nel backup). Valgono tutte le varianti comuni (*zwanzig nach drei* / *zehn vor halb vier*) e anche le forme regionali *viertel vier* e *dreiviertel vier*. Il pulsante **Cheat sheet** riassume le regole: *halb* guarda all'ora dopo, *ein Uhr* ma *Viertel nach eins*, le domande *Wie spät ist es?* / *Um wie viel Uhr?*, con esempi da ascoltare.
- **Frasi** (sezione a parte): nella scheda Add scegli **Words | Phrases | Verbs** prima di caricare la foto, così ognuno usa il suo prompt. Per le frasi il modello estrae modi di dire, frasi utili e domande, **risolve gli esercizi a buchi** (es. "Wie heißt die Frage?": dalla risposta ricostruisce la domanda), aggiunge varianti corrette, traduzione inglese, nota per i modi di dire e una categoria (riusando le esistenti). Con **Frasi**, dalla stessa foto e in parallelo vengono estratte anche le **parole** e i **verbi** (i verbi solo nella loro sezione, e coniugati solo se nuovi); le revisioni si aprono una dopo l'altra e ognuna si salva o si annulla per conto suo. Si può disattivare in **Settings → Phrase import**; con **Words** o **Verbs** si estrae solo quel tipo. Le frasi sono centralizzate: niente doppioni, revisione prima del salvataggio, elenco e modifica nella scheda Vocabulary (**Words | Phrases | Verbs**). Esercizi:
  - ricomponi la frase con i tasselli;
  - traduci e scrivi;
  - domanda dalla risposta;
  - completa la parola mancante;
  - dettato (anche lento);
  - pronuncia.

  Ogni esercizio ha la sua percentuale; "Automatico" va dal ricomporre allo scrivere e dire la frase; 2 frasi già viste entrano in ogni Bonus.
- **Verbi** (sezione a parte): in Add scegli **Verbs**. L'estrazione va per gradi: prima il modello legge dalla foto solo gli infiniti, poi l'app scarta quelli già nel vocabolario e chiede la coniugazione (senza foto, quindi pochi token) solo per i verbi nuovi. Il prompt dedicato restituisce ogni verbo con il presente e il **Präteritum** delle 6 persone (separabili con il prefisso in fondo, riflessivi con il pronome), il gruppo (regolari, cambio vocalico, irregolari, modali, separabili, riflessivi) e una nota su cosa fare attenzione. Esercizi:
  - scegli la forma tra 4 (con errori tipici come *fahrst*);
  - scrivi la forma;
  - tabella completa;
  - che persona è (le forme uguali, es. *macht* = er/ihr, valgono tutte);
  - pronuncia "du fährst";
  - giochi di traduzione come per le parole: scegli il verbo tedesco, scrivi EN → DE (con o senza «sich»), scrivi DE → EN, pronuncia l'infinito.

  Gli esercizi sono divisi per tempo: **Translation**, **Present · Präsens** e **Preterite · Präteritum** (gli stessi cinque giochi di coniugazione, con l'etichetta PRÄTERITUM, e tra le opzioni anche la forma del presente come errore tipico). I verbi salvati prima del Präteritum lo ricevono con **Add the preterite with AI** (solo le forme, pochi token) o a mano dalla scheda del verbo; fino ad allora saltano i giochi al passato. «Automatico» aggiunge il Präteritum un passo dopo il presente.

  I verbi non stanno tra le parole: un import di **Words** manda i verbi trovati nella loro sezione (coniugando solo quelli nuovi), e se tra le parole ce n'erano già, in Vocabulary → Words compare **Move N verbs to Verbs**, che li coniuga con l'AI, conserva emoji, significato e ripasso, ed elimina la parola (se il verbo c'è già, la parola viene solo tolta).

  Percentuale per esercizio e per gruppo (Traduzione / Presente / Präteritum), filtro per gruppo, modalità automatica, 2 verbi già visti in ogni Bonus, elenco e modifica in Vocabulary (**Words | Phrases | Verbs**).
- **Grammar pills** (scheda **Grammar**): in cima c'è il **corso A1** del libro, nell'ordine del libro: 9 capitoli e 31 argomenti (dai pronomi personali e il presente fino alle Wechselpräpositionen), con il conteggio degli argomenti padroneggiati e il pulsante **Next up** sul primo senza stella. Le lezioni e gli esercizi di un argomento usano le situazioni del suo capitolo (salutare, ordinare al ristorante, appuntamenti, lavoro, dal medico, viaggi, regali, casa e città) e solo la grammatica vista fino a lì. Sotto, **Beyond the course** raccoglie gli argomenti A2–B1 e quelli scritti da te. Le 31 lezioni del corso sono già scritte e incluse nell'app (`Packages/LearnCore/Sources/LearnCore/Resources/grammar-a1-*.json`, un file per capitolo): si aprono subito, anche offline, senza OpenRouter. Per gli argomenti fuori dal corso OpenRouter scrive la **mini-lezione** al primo tocco, e poi resta salvata. Ogni lezione ha:
  - 4–6 card brevi: l'idea e **quando si usa** (situazioni reali), come funziona passo passo con tabelle ed esempi da ascoltare, un trucco per ricordare e gli errori tipici;
  - tra una card e l'altra **3 giochini** veloci: smista (es. Akkusativ o Dativ), abbina (ich → mich), scegli la forma giusta;
  - **Ready-made exercises** (offline): ogni argomento del corso A1 ha 12 esercizi già scritti e inclusi nell'app (`Packages/LearnCore/Sources/LearnCore/Resources/practice-a1-*.json`): scelta multipla, completa il buco, ricomponi la frase, trasforma, abbina, smista. Usano parole comuni invece delle tue, funzionano senza rete e senza chiave OpenRouter; ogni giro ne pesca 10, prima i punti sbagliati di recente e poi quelli non visti nel giro precedente. Punteggio, stella ed errori contano come gli altri esercizi, e gli esercizi scritti con le tue parole restano dove sono. Senza chiave, alla fine della lezione partono questi;
  - **All tables at a glance**: in ogni pillola del corso (se l'argomento ne ha) una schermata con tutte le tabelle insieme, prima quelle di riferimento (es. tutti i pronomi, tutte le desinenze, tutte le preposizioni con il caso, `reference-a1.json`) e poi quelle della lezione. Il pulsante ⊞ in alto nella scheda Grammar apre **All tables**: le tabelle di tutto il corso per capitolo, con la ricerca (es. «zum», «mich», «dativ»);
  - **Practice with my words**: esercizi sull'argomento costruiti sul **tuo vocabolario** (parole con articolo e plurale, verbi con le forme, frasi; prima quelle già studiate): scelta multipla, completa il buco, ricomponi la frase, trasforma (es. al Perfekt), abbina. Le risposte scritte non hanno tolleranza per i refusi (la grammatica sta nelle desinenze), ma ae/oe/ue/ss valgono; «I was right» corregge un errore del modello. Uno sbagliato torna una volta alla fine;
  - **New exercises** genera un nuovo set con altre parole e ripropone i punti sbagliati di recente. Ogni pillola ha percentuale (media degli ultimi 3 giri), stella all'80%, errori recenti e un riassunto («Cheat sheet»). Il tempo conta per l'obiettivo giornaliero; le pillole sono nel backup.
  - **Ask the tutor**: in ogni pillola (e con 💬 durante la lezione) una chat per i dubbi, in italiano o in inglese. Si può mandare anche una **foto** del libro o di un esercizio (fotocamera o libreria) e chiedere su quello. Per costare poco, a ogni domanda vanno al modello solo un riassunto della lezione, gli errori recenti su quell'argomento e gli **ultimi 12 messaggi**; una foto viene rimandata solo finché è tra gli ultimi 4 messaggi, poi resta una nota «[photo sent earlier]». Risposte brevi, senza ragionamento: circa 0,1–0,2 centesimi a domanda con Gemini Flash, un po' di più con una foto. La chat resta nella pillola (anche nel backup); le foto restano solo sul telefono.
  - Il modello si sceglie in **Settings → Grammar pills model**: di base è lo stesso dell'estrazione; si può passare a uno più forte (Gemini 2.5 Pro, Claude Sonnet o qualsiasi id OpenRouter) se spiegazioni o esercizi non sono abbastanza precisi.
- **Obiettivo giornaliero e lezione del giorno** (in cima alla scheda Study):
  - scegli 5, 10, 15 o 20 minuti al giorno; conta il **tempo attivo** negli esercizi (pause lunghe escluse), con anello di avanzamento, **serie di giorni** (un giorno saltato a settimana è perdonato), **storico** a 7/30 giorni e **promemoria** locale solo nei giorni in cui l'obiettivo non è ancora raggiunto;
  - ogni giorno l'app prepara in locale una **lezione** della durata dell'obiettivo: i tuoi errori recenti (registrati con risposta data e risposta giusta), due temi in focus che ruotano, il ripasso in scadenza, qualche novità e un po' di numeri. Si riprende da dove l'hai lasciata e alla fine chiede "Too easy / Just right / Too hard" per regolare le lezioni successive;
  - **Ask the coach** (su richiesta, OpenRouter): scrivi cosa vuoi oggi ("I have a test on separable verbs tomorrow"); il coach riceve un riassunto dei tuoi progressi ed errori e assembla la lezione **solo con il tuo materiale**, con un breve messaggio sul perché.
- L'icona a forma di occhio in alto a destra di ogni card nasconde o mostra le emoji in tutti gli esercizi; la stessa scelta è in **Settings → Study**.
- La pronuncia usa il riconoscimento vocale Apple in tedesco, on-device.
- Nella scheda **Vocabulary** un solo campo di ricerca cerca insieme parole, frasi e verbi (tedesco, inglese, temi, varianti, forme coniugate; maiuscole, ä/ae/a e ß/ss non contano) e mostra i risultati divisi in **Words**, **Phrases** e **Verbs**.
- **Eliminare parole**: scorri a sinistra su una parola (anche nei risultati di ricerca), tieni premuto per il menu **Delete**, usa **Delete word** in fondo alla sua scheda, oppure dal menu filtri **Select words to delete** per sceglierne tante insieme (con «Select all») ed eliminarle in un colpo. I set di parole che le contenevano le saltano.
- **Rimuovere i duplicati**: se una parola è salvata più volte (maiuscole, punteggiatura, ä/ae e l'articolo scritto nella parola non contano; *der See* e *die See* restano due parole, mentre una copia senza articolo si unisce a quella che ce l'ha), in cima a Vocabulary → Words compare «N words are saved more than once». La revisione mostra ogni gruppo con la copia tenuta (quella con più risposte, a parità la più vecchia): **Merge** unisce le traduzioni, completa articolo, plurale, parti ed emoji mancanti, somma le risposte e sposta i set di parole sulla copia tenuta; **Merge all** fa tutto insieme.
- **Controllo duplicati quando aggiungi a mano**: mentre scrivi una parola nuova (con + in Vocabulary) l'app avvisa se c'è già; al salvataggio scegli se **aggiungerla a quella esistente** (ne conserva i progressi e unisce le traduzioni) o salvarla comunque come parola separata.
- **Statistiche per parola**: la scheda di ogni parola salvata ha la sezione **Statistics** (livello, padronanza, risposte giuste e sbagliate, precisione, volte dimenticata, serie e prossimo ripasso per area). In **Settings → Statistics** c'è la dashboard: totali, parole per livello (New, Learning, Known, Mastered, Struggling) e le classifiche **Most missed** (per percentuale di errori, poi numero di errori) e **Known best** (almeno 3 risposte; la padronanza pesa le risposte giuste, quanto dura il ricordo tra un ripasso e l'altro e la serie attuale), top 10/25/50; tocca una parola per aprirla.
- **Assistente** ✨: un pulsante rotondo galleggia sopra ogni schermata (anche sopra esercizi e schede aperte); si trascina e si aggancia al lato più vicino, si sposta sopra la tastiera e rimbalza quando cambia la schermata. Toccalo per chiedere qualcosa in italiano o in inglese: l'assistente riceve una breve descrizione della schermata attiva (l'esercizio con domanda, opzioni e risposta data; la parola che stai modificando con la sua storia; l'elenco delle parole visibili; la dashboard…) e propone domande adatte. Durante un esercizio non ancora risposto dà prima un indizio. La conversazione continua tra le schermate finché non la cancelli (resta solo in memoria); usa il modello delle Grammar pills. Si nasconde da **Settings → Assistant**.
- Puoi esportare e importare il vocabolario in JSON, con merge.

## Setup

Requisiti: Mac con Xcode 15.3 o superiore e [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
brew install xcodegen
xcodegen            # genera LearnCards.xcodeproj da project.yml
open LearnCards.xcodeproj
```

In Xcode, apri target LearnCards → Signing & Capabilities e scegli il tuo team (va bene un Apple ID gratuito). Poi collega l'iPhone ed esegui con ⌘R.

> Il file `.xcodeproj` è generato e non è versionato: dopo ogni `git pull` rilancia `xcodegen`. Il team va riselezionato, oppure puoi aggiungere `DEVELOPMENT_TEAM: <TEAM_ID>` in `project.yml`.

Al primo avvio:

1. Crea una API key su <https://openrouter.ai/keys> e caricaci qualche dollaro di credito.
2. In app vai su **Settings → OpenRouter**, incolla la key e premi Save API key. La key finisce nel Portachiavi.
3. Il modello predefinito è `google/gemini-2.5-flash` (circa mezzo centesimo a foto). Puoi cambiarlo con uno dei preset o con un qualsiasi id di openrouter.ai/models che accetti immagini.

## Test

La logica (verifica risposte, SRS, costruzione esercizi, parsing della risposta del modello, backup) sta nel package `Packages/LearnCore`, che dipende solo da Foundation:

```sh
cd Packages/LearnCore
swift test
```

## Struttura

```
project.yml              spec XcodeGen
Packages/LearnCore/      logica pura + test
App/
  LearnCardsApp.swift    entry point e tab
  Model/Word.swift       modello SwiftData
  Services/              OpenRouter, Keychain, speech, TTS, backup, impostazioni
  Views/                 Study, Vocabulary, Add, Settings
```

## Backup

Il vocabolario esiste solo su questo iPhone, quindi conviene fare un backup ogni tanto: **Settings → Export vocabulary** (su File, iCloud Drive, AirDrop...). Il file JSON contiene parole, temi, i calendari di ripasso delle tre aree e le serie di risposte giuste (per area e per tipo di esercizio) che muovono le percentuali del percorso, più frasi, verbi, lo storico degli esercizi sui numeri, il tempo di studio e gli errori recenti, ma non la API key. I backup della prima versione (schema 1) si importano ancora: le parole finiscono nel tema "Misc" (i vecchi temi "Varie" e la categoria "Frasi utili" vengono rinominati in "Misc" e "Useful phrases" al primo avvio).

L'import offre due modalità:

- **Merge**: per ogni parola tiene la versione modificata o ripassata più di recente.
- **Replace everything**: cancella il vocabolario attuale e lo rimpiazza con il backup.

## Icona

`design/AppIcon.svg` è il sorgente dell'icona: una pila di flashcard nei colori della bandiera tedesca con una "Ä". Il PNG 1024×1024 usato da Xcode è in `App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png`; se modifichi l'SVG, riesportalo a quella dimensione, senza trasparenza (il font è Inter Display Black).
