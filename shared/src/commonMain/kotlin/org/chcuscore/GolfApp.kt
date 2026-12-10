package org.chcuscore

import kotlin.math.abs
import kotlin.uuid.ExperimentalUuidApi
import kotlin.uuid.Uuid

/*
 * Façade pour les écrans (SwiftUI et Jetpack Compose).
 * Elle n'expose que des types simples (String, Int, Boolean, listes) pour rester
 * facile à appeler depuis Swift : 0 ou -1 tiennent lieu de « vide » là où Kotlin aurait un null.
 */

// ---- Brouillons modifiables par les écrans ----

class HoleDraft(val number: Int, var par: Int, var strokeIndex: Int)

class LoopDraft(val id: String, var name: String, val holes: List<HoleDraft>) {
    var slopeText: String = ""
    var sssText: String = ""
}

class CourseDraft(
    val id: String,
    var name: String,
    /** 0 = boucles de 9 trous (une ou plusieurs), 1 = 18 trous. */
    val kind: Int,
    loops: List<LoopDraft>,
) {
    private val loopList = loops.toMutableList()

    val loops: List<LoopDraft> get() = loopList.toList()

    var slope18Text: String = ""
    var sss18Text: String = ""

    internal fun add(loop: LoopDraft) { loopList += loop }

    internal fun removeAt(index: Int) { if (loopList.size > 1 && index in loopList.indices) loopList.removeAt(index) }
}

/** Choix de composition proposé pour un 18 trous (les boucles de 9 utilisent deux sélecteurs). */
class RoundChoice(val label: String, val tours: List<String>)

/** Ligne de la carte de score. */
class CardRow(
    val label: String,
    val par: String,
    val cells: List<String>,
    /** Index de la colonne gagnante du trou (match play), -1 sinon. */
    val winnerColumn: Int,
    val isTotal: Boolean,
    /** État du match play après ce trou (« CHCU 1 Up », « Égalité »…), vide sinon. */
    val match: String = "",
)

class CardSection(val title: String, val rows: List<CardRow>)

@OptIn(ExperimentalUuidApi::class)
class GolfApp(val store: GolfStore) {

    /** Incrémenté à chaque modification ; les écrans s'en servent pour se rafraîchir. */
    var revision: Int = 0
        private set

    private inline fun <T> change(block: () -> T): T = block().also { revision++ }

    init {
        // Les parties supprimées depuis plus de deux mois sont effacées au lancement.
        store.purgeDeletedGames()
    }

    // ---- Joueurs ----

    fun players(): List<Player> = store.activePlayers

    fun player(id: String): Player? = store.player(id)

    fun fullName(p: Player): String = listOf(p.firstName, p.lastName).filter { it.isNotBlank() }.joinToString(" ")

    /** Code proposé, ou "" s'il faut le saisir à la main. */
    fun proposeCode(firstName: String, lastName: String, exceptId: String): String =
        store.proposeCode(firstName, lastName, exceptId.ifEmpty { null }) ?: ""

    /** Message d'erreur pour un code saisi, ou "" s'il est acceptable. */
    fun checkCode(code: String, exceptId: String): String {
        val taken = store.data.players.filter { it.id != exceptId }.map { it.code }.toSet()
        return PlayerCodes.check(PlayerCodes.letters(code), taken) ?: ""
    }

    @Throws(StoreException::class)
    fun savePlayer(
        id: String, firstName: String, lastName: String, code: String, indexText: String,
        colorHex: String, email: String, phone: String,
    ): Player = change {
        val index = indexText.trim().replace(',', '.').takeIf { it.isNotEmpty() }?.let {
            it.toDoubleOrNull() ?: throw StoreException("Index invalide.")
        }
        store.savePlayer(
            Player(
                id, firstName.trim(), lastName.trim(), code, index, colorHex,
                email.trim().ifEmpty { null }, phone.trim().ifEmpty { null },
            ),
        )
    }

    fun indexText(p: Player): String = p.index?.let { formatIndex(it) } ?: ""

    fun removePlayer(id: String) = change { store.removePlayer(id) }

    // ---- Parcours ----

    fun courses(): List<Course> = store.activeCourses

    fun course(id: String): Course? = store.course(id)

    /** 0 = boucles de 9 trous, 1 = 18 trous. */
    fun courseKind(c: Course): Int = if (c.layout == CourseLayout.NINE) 0 else 1

    fun courseSummary(c: Course): String = when (c.layout) {
        CourseLayout.NINE ->
            if (c.loops.size == 1) "9 trous" else "${c.loops.size} boucles de 9 trous · " + c.loops.joinToString(" / ") { it.name }
        CourseLayout.EIGHTEEN -> "18 trous"
    }

    /**
     * Nouveau parcours : par 3 partout et classement HCP provisoire, à corriger.
     * (Pas de nom commençant par « new » : Objective-C le réserve et Kotlin le renommerait côté Swift.)
     */
    fun createCourseDraft(kind: Int, name: String): CourseDraft {
        fun loop(id: String, loopName: String, first: Int, si: (Int) -> Int) =
            LoopDraft(id, loopName, (0 until 9).map { HoleDraft(first + it, 3, si(it)) })
        val loops = if (kind == 0) listOf(loop(newLoopId(), "Boucle 1", 1) { it + 1 })
        else listOf(loop("A", "Aller", 1) { 2 * it + 1 }, loop("B", "Retour", 10) { 2 * it + 2 })
        return CourseDraft("", name, kind, loops)
    }

    /** Ajoute une boucle de 9 trous (parcours de boucles de 9 uniquement). */
    fun addLoop(d: CourseDraft) {
        if (d.kind != 0) return
        d.add(LoopDraft(newLoopId(), "Boucle ${d.loops.size + 1}", (1..9).map { HoleDraft(it, 3, it) }))
    }

    /** Retire une boucle du brouillon (il en reste toujours au moins une). */
    fun removeLoop(d: CourseDraft, index: Int) = d.removeAt(index)

    private fun newLoopId(): String = Uuid.random().toString().take(8)

    fun editCourseDraft(c: Course): CourseDraft {
        val draft = CourseDraft(
            c.id, c.name, courseKind(c),
            c.loops.map { l ->
                LoopDraft(l.id, l.name, l.holes.sortedBy { it.number }.map { HoleDraft(it.number, it.par ?: 0, it.strokeIndex) }).apply {
                    slopeText = l.rating.slope?.toString() ?: ""
                    sssText = l.rating.sss?.let(::formatIndex) ?: ""
                }
            },
        )
        draft.slope18Text = c.rating18.slope?.toString() ?: ""
        draft.sss18Text = c.rating18.sss?.let(::formatIndex) ?: ""
        return draft
    }

    /** Valeur maximale du classement HCP pour ce brouillon (9 ou 18). */
    fun maxStrokeIndex(d: CourseDraft): Int = if (d.kind == 0) 9 else 18

    /** Libellé des Slope/SSS d'une boucle : « aller » / « retour » sur un 18 trous. */
    fun loopRatingLabel(d: CourseDraft, index: Int): String =
        if (d.kind == 1) (if (index == 0) "aller" else "retour") else ""

    /** Anomalies du brouillon (classements en double, etc.), vide s'il est enregistrable. */
    fun draftErrors(d: CourseDraft): List<String> {
        val errors = mutableListOf<String>()
        if (d.name.isBlank()) errors += "Donnez un nom au parcours."
        errors += runCatching { toCourse(d).validate() }.getOrElse { listOf(it.message ?: "Valeur invalide.") }
        return errors
    }

    @Throws(StoreException::class)
    fun saveCourse(d: CourseDraft): Course = change {
        draftErrors(d).firstOrNull()?.let { throw StoreException(it) }
        store.saveCourse(toCourse(d))
    }

    private fun toCourse(d: CourseDraft): Course {
        val layout = if (d.kind == 0) CourseLayout.NINE else CourseLayout.EIGHTEEN
        return Course(
            d.id, d.name.trim(), layout,
            d.loops.map { l ->
                Loop(
                    l.id, l.name.trim().ifEmpty { "Boucle" },
                    l.holes.map { Hole(it.number, it.par.takeIf { p -> p > 0 }, it.strokeIndex) },
                    rating(l.slopeText, l.sssText),
                )
            },
            if (d.kind == 1) rating(d.slope18Text, d.sss18Text) else Rating(),
        )
    }

    private fun rating(slope: String, sss: String): Rating {
        val sl = slope.trim().takeIf { it.isNotEmpty() }?.let { it.toIntOrNull() ?: throw StoreException("Slope invalide.") }
        val ss = sss.trim().replace(',', '.').takeIf { it.isNotEmpty() }?.let { it.toDoubleOrNull() ?: throw StoreException("SSS invalide.") }
        return Rating(sl, ss)
    }

    fun removeCourse(id: String) = change { store.removeCourse(id) }

    // ---- Création d'une partie ----

    /**
     * Vrai si la partie se compose avec deux sélecteurs (premier tour, second tour ou rien) :
     * parcours de boucles de 9 trous. Sinon, choisir parmi [roundChoices].
     */
    fun usesLoopSelectors(c: Course): Boolean = c.layout == CourseLayout.NINE

    /** Choix de composition pour un 18 trous. */
    fun roundChoices(c: Course): List<RoundChoice> = when (c.layout) {
        CourseLayout.NINE -> emptyList()
        CourseLayout.EIGHTEEN -> listOf(
            RoundChoice("18 trous (aller puis retour)", listOf(c.loops[0].id, c.loops[1].id)),
            RoundChoice("18 trous (retour puis aller)", listOf(c.loops[1].id, c.loops[0].id)),
            RoundChoice("9 aller", listOf(c.loops[0].id)),
            RoundChoice("9 retour", listOf(c.loops[1].id)),
        )
    }

    /** Trou de départ par défaut : le premier trou du premier tour (10 pour « retour puis aller »). */
    fun defaultStartHole(courseId: String, tours: List<String>): Int {
        val c = course(courseId) ?: return 1
        if (tours.isEmpty()) return 1
        return c.loop(tours[0]).holes.minOf { it.number }
    }

    /** Trous possibles pour le départ en shotgun. */
    fun startHoleOptions(courseId: String, tours: List<String>): List<Int> {
        val c = course(courseId) ?: return emptyList()
        if (tours.isEmpty()) return emptyList()
        if (c.layout == CourseLayout.EIGHTEEN && tours.size == 2 && tours[0] != tours[1]) return (1..18).toList()
        return c.loop(tours[0]).holes.map { it.number }.sorted()
    }

    /**
     * Démarre une partie.
     * En match play, sideA et sideB sont les deux camps (1 ou 2 joueurs chacun).
     * En stroke play, chaque joueur de sideA joue pour lui-même (sideB est ignoré).
     * pairFormat : 0 = aucun, 1 = scramble, 2 = meilleure balle, 3 = foursome.
     * playedAt : date et heure de la partie en ms depuis 1970, 0 = maintenant.
     */
    @Throws(StoreException::class)
    fun startGame(
        courseId: String, tours: List<String>, startHole: Int, matchPlay: Boolean,
        sideA: List<String>, sideB: List<String>, pairFormat: Int, resultOnly: Boolean,
        playedAt: Long,
    ): Game = change {
        val sides = if (matchPlay) listOf(Side(sideA), Side(sideB)) else sideA.map { Side(listOf(it)) }
        val format = when (pairFormat) {
            1 -> PairFormat.SCRAMBLE
            2 -> PairFormat.FOURBALL
            3 -> PairFormat.FOURSOME
            else -> null
        }
        store.startGame(
            courseId, RoundPlan(tours, startHole),
            if (matchPlay) GameMode.MATCH_PLAY else GameMode.STROKE_PLAY,
            sides, format,
            if (resultOnly) ScoringMode.HOLE_RESULT else ScoringMode.STROKES,
            playedAt.takeIf { it > 0 },
        )
    }

    // ---- Parties ----

    fun games(): List<Game> = store.games

    fun game(id: String): Game? = store.game(id)

    /** Supprime la partie : elle est masquée et reste rétablissable pendant deux mois. */
    fun removeGame(id: String) = change { store.removeGame(id) }

    /** Parties supprimées, encore rétablissables. */
    fun deletedGames(): List<Game> = store.deletedGames

    @Throws(StoreException::class)
    fun restoreGame(id: String): Game = change { store.restoreGame(id) }

    /** Date d'effacement définitif d'une partie supprimée (ms depuis 1970), 0 si elle n'est pas supprimée. */
    fun eraseDate(g: Game): Long = g.deletedAt?.let { it + GolfStore.DELETED_RETENTION_MS } ?: 0L

    /** Vrai si l'appli ne contient encore aucune donnée : rien à sauvegarder, accueil du premier lancement. */
    fun isEmpty(): Boolean = store.isEmpty

    fun isMatchPlay(g: Game): Boolean = g.mode == GameMode.MATCH_PLAY

    fun isResultOnly(g: Game): Boolean = g.scoring == ScoringMode.HOLE_RESULT

    fun sideNames(g: Game): List<String> = g.sides.map(store::sideName)

    fun gameTitle(g: Game): String = sideNames(g).joinToString(if (isMatchPlay(g)) " – " else ", ")

    fun formatLabel(g: Game): String {
        val parts = mutableListOf(if (isMatchPlay(g)) "Match play" else "Stroke play")
        when (g.pairFormat) {
            PairFormat.SCRAMBLE -> parts += "scramble"
            PairFormat.FOURBALL -> parts += "meilleure balle"
            PairFormat.FOURSOME -> parts += "foursome"
            null -> {}
        }
        val tours = g.holes.map { it.loopName }.distinct().let { names ->
            val perTour = g.holes.groupBy { it.tour }.values.map { it.first().loopName }
            if (names.size == 1 && perTour.size == 2) "${names[0]} ×2" else perTour.joinToString(" + ")
        }
        parts += "${g.holes.size} trous ($tours)"
        if (g.holes.isNotEmpty() && g.holes[0].number != 1) parts += "départ du ${g.holes[0].number}"
        return parts.joinToString(" · ")
    }

    /** État : match play (« CHCU 2 Up · 5 à jouer ») ou classement en stroke play ; préfixé si la partie a été terminée avant la fin. */
    fun status(g: Game): String {
        val names = sideNames(g)
        if (isMatchPlay(g)) {
            val s = g.matchStatus()
            // Partie complète ou match déjà joué : résultat normal, même si elle a été marquée terminée.
            if (!g.isStopped || s.decision != null || s.remaining == 0) return s.describe(names)
            val after = "après ${s.played} trou${if (s.played > 1) "s" else ""}"
            return when {
                s.played == 0 -> "Terminée avant le premier trou"
                s.lead == 0 -> "Terminée · égalité $after"
                else -> "Terminée · ${names[if (s.lead > 0) 0 else 1]} ${abs(s.lead)} Up $after"
            }
        }
        val ranking = g.strokePlayRanking()
        val prefix = if (g.isStopped) "Terminée · " else ""
        if (ranking.all { it.second.holes == 0 }) return if (g.isStopped) "Terminée avant le premier trou" else "Pas commencé"
        if (names.size == 1) return "$prefix${names[0]} : ${totalText(ranking[0].second)}"
        return prefix + ranking.mapIndexed { i, (side, t) -> "${i + 1}. ${names[side]} ${totalText(t)}" }.joinToString(" · ")
    }

    fun isFinished(g: Game): Boolean =
        g.isStopped || if (isMatchPlay(g)) g.matchStatus().isFinished
        else g.balls.all { b -> g.holes.indices.all { g.score(b.index, it) != null } }

    fun isStopped(g: Game): Boolean = g.isStopped

    /** Vrai si le match play est joué avant la fin (ex. 3 & 2) : on peut terminer ou continuer hors match. */
    fun isMatchDecided(g: Game): Boolean = isMatchPlay(g) && g.matchStatus().decision != null

    /** Change la date et l'heure de la partie (ms depuis 1970). */
    @Throws(StoreException::class)
    fun setGameDate(gameId: String, playedAt: Long): Game = change { store.setGameDate(gameId, playedAt) }

    @Throws(StoreException::class)
    fun stopGame(gameId: String): Game = change { store.stopGame(gameId) }

    @Throws(StoreException::class)
    fun resumeGame(gameId: String): Game = change { store.resumeGame(gameId) }

    fun firstIncompleteHole(g: Game): Int = g.firstIncompleteHole()

    fun holeCount(g: Game): Int = g.holes.size

    fun holeTitle(g: Game, hole: Int): String {
        val h = g.holes[hole]
        val multiLoop = g.holes.map { it.loopName }.distinct().size > 1 || g.holes.map { it.tour }.distinct().size > 1
        return if (multiLoop) "Trou ${h.number} · ${h.loopName}" else "Trou ${h.number}"
    }

    fun holeSubtitle(g: Game, hole: Int): String {
        val h = g.holes[hole]
        val parts = mutableListOf("${hole + 1}/${g.holes.size}")
        if (g.holes.map { it.tour }.distinct().size > 1) parts += "tour ${h.tour + 1}"
        h.par?.let { parts += "par $it" }
        return parts.joinToString(" · ")
    }

    /** Par du trou, 0 s'il n'est pas renseigné. */
    fun holePar(g: Game, hole: Int): Int = g.holes[hole].par ?: 0

    /**
     * État du match à afficher à côté de chaque camp sur la page du trou : « 2 Up » (ou « 3 & 2 »
     * une fois le match joué) à côté du camp qui mène, « = » à côté des deux en cas d'égalité,
     * rien avant le premier trou ni en stroke play.
     */
    fun sideLeadTexts(g: Game): List<String> {
        if (!isMatchPlay(g)) return g.sides.map { "" }
        val s = g.matchStatus()
        val d = s.decision
        return when {
            d != null -> g.sides.indices.map { if (it == d.winner) (if (d.toPlay == 0) "${d.margin} Up" else "${d.margin} & ${d.toPlay}") else "" }
            s.played == 0 -> g.sides.map { "" }
            s.lead == 0 -> g.sides.map { "=" }
            else -> g.sides.indices.map { if (it == (if (s.lead > 0) 0 else 1)) "${abs(s.lead)} Up" else "" }
        }
    }

    /** Camp qui mène le match (0 ou 1), -1 en cas d'égalité, avant le premier trou ou en stroke play. */
    fun leadingSide(g: Game): Int {
        if (!isMatchPlay(g)) return -1
        val s = g.matchStatus()
        s.decision?.let { return it.winner }
        return when {
            s.lead > 0 -> 0
            s.lead < 0 -> 1
            else -> -1
        }
    }

    /** « 5 trous à jouer » en match play tant que le match n'est pas joué ; vide sinon. */
    fun remainingText(g: Game): String {
        if (!isMatchPlay(g) || g.isStopped) return ""
        val s = g.matchStatus()
        if (s.decision != null || s.remaining == 0) return ""
        return if (s.remaining == 1) "1 trou à jouer" else "${s.remaining} trous à jouer"
    }

    /** Libellé de chaque balle à saisir (code joueur, ou codes de l'équipe). */
    fun ballLabels(g: Game): List<String> =
        g.balls.map { b -> b.playerIds.joinToString(" & ") { store.player(it)?.code ?: "?" } }

    /** Couleur (hex) de chaque balle : celle du premier joueur. */
    fun ballColors(g: Game): List<String> =
        g.balls.map { b -> store.player(b.playerIds.first())?.colorHex ?: "#2E7D32" }

    /** Camp de chaque balle. */
    fun ballSides(g: Game): List<Int> = g.balls.map { it.side }

    /** Coups saisis, 0 si vide. */
    fun scoreValue(g: Game, ball: Int, hole: Int): Int = g.score(ball, hole) ?: 0

    @Throws(StoreException::class)
    fun setScore(gameId: String, ball: Int, hole: Int, value: Int): Game =
        change { store.setScore(gameId, ball, hole, value.takeIf { it > 0 }) }

    /** Résultat noté : -1 vide, 0 ou 1 camp gagnant, 2 partagé. */
    fun outcomeValue(g: Game, hole: Int): Int = when (g.outcomes.getOrNull(hole)) {
        HoleOutcome.SIDE_0 -> 0
        HoleOutcome.SIDE_1 -> 1
        HoleOutcome.HALVED -> 2
        null -> -1
    }

    @Throws(StoreException::class)
    fun setOutcome(gameId: String, hole: Int, value: Int): Game = change {
        val outcome = when (value) {
            0 -> HoleOutcome.SIDE_0
            1 -> HoleOutcome.SIDE_1
            2 -> HoleOutcome.HALVED
            else -> null
        }
        store.setOutcome(gameId, hole, outcome)
    }

    /** Vainqueur du trou en match play : -1 pas de résultat, 0 ou 1 camp, 2 partagé. */
    fun holeWinner(g: Game, hole: Int): Int = when (val r = g.holeResult(hole)) {
        is HoleResult.Won -> r.side
        HoleResult.Halved -> 2
        null -> -1
    }

    fun holeResultText(g: Game, hole: Int): String = when (val w = holeWinner(g, hole)) {
        0, 1 -> "${sideNames(g)[w]} gagne le trou"
        2 -> "Trou partagé"
        else -> ""
    }

    /** Totaux de chaque camp sur toute la partie (« 27 (par) »), vide en saisie au résultat seul. */
    fun sideTotalTexts(g: Game): List<String> =
        if (isResultOnly(g)) g.sides.map { "" } else g.sides.indices.map { totalText(g.sideTotals(it)) }

    // ---- Carte de score ----

    /** En-têtes de colonnes de la carte (une par balle, ou une par camp en saisie au résultat). */
    /** Colonnes de base : une par balle, ou une par camp en saisie au résultat. */
    private fun baseColumns(g: Game): List<String> = if (isResultOnly(g)) sideNames(g) else ballLabels(g)

    private fun baseColumnSides(g: Game): List<Int> = if (isResultOnly(g)) g.sides.indices.toList() else g.balls.map { it.side }

    /**
     * Disposition des colonnes affichées : index de colonne de base (≥ 0), ou -(camp + 1) pour la colonne
     * d'avance du match play, placée juste à droite des colonnes de ce camp.
     */
    private fun layout(g: Game): List<Int> {
        val sides = baseColumnSides(g)
        val result = mutableListOf<Int>()
        sides.forEachIndexed { i, s ->
            result += i
            if (isMatchPlay(g) && sides.lastIndexOf(s) == i) result += -(s + 1)
        }
        return result
    }

    /** En-têtes des colonnes de la carte ; les colonnes d'avance du match play ont un en-tête vide. */
    fun cardColumns(g: Game): List<String> {
        val base = baseColumns(g)
        return layout(g).map { if (it >= 0) base[it] else "" }
    }

    /** Index des colonnes d'avance du match play (« 1 Up », « 3 & 2 »…), pour leur mise en forme. */
    fun leadColumns(g: Game): List<Int> = layout(g).withIndex().filter { it.value < 0 }.map { it.index }

    fun scorecard(g: Game): List<CardSection> {
        val sections = mutableListOf<CardSection>()
        val tours = g.holes.groupBy { it.tour }
        val multiTour = tours.size > 1
        tours.forEach { (tour, holes) ->
            val title = if (multiTour) "Tour ${tour + 1} · ${holes.map { it.loopName }.distinct().joinToString(" / ")}"
            else holes.map { it.loopName }.distinct().joinToString(" / ")
            val progress = progressDetail(g)
            val rows = holes.map { h -> holeRow(g, h, progress[h.order]) }.toMutableList()
            if (!isResultOnly(g)) rows += totalRow(g, "Total", tour)
            sections += CardSection(title, rows)
        }
        if (multiTour && !isResultOnly(g)) sections += CardSection("Partie", listOf(totalRow(g, "Total", null)))
        return sections
    }

    /** État du match après un trou : texte complet (partage) et texte court par camp (colonnes d'avance). */
    private class Progress(val label: String, val leads: List<String>)

    private fun progressDetail(g: Game): List<Progress> {
        val none = Progress("", g.sides.map { "" })
        if (!isMatchPlay(g)) return g.holes.map { none }
        val names = sideNames(g)
        val total = g.holes.size
        var lead = 0
        var played = 0
        var decided = false
        return g.holes.indices.map { h ->
            val r = g.holeResult(h) ?: return@map none
            if (decided) return@map Progress("Hors match", listOf("", ""))
            played++
            if (r is HoleResult.Won) lead += if (r.side == 0) 1 else -1
            val remaining = total - played
            val side = if (lead > 0) 0 else 1
            fun only(text: String) = List(2) { if (it == side) text else "" }
            when {
                abs(lead) > remaining -> {
                    decided = true
                    val short = if (remaining == 0) "${abs(lead)} Up" else "${abs(lead)} & $remaining"
                    Progress("${names[side]} gagne $short", only(short))
                }
                lead == 0 && remaining == 0 -> Progress("Match nul", listOf("=", "="))
                lead == 0 -> Progress("Égalité", listOf("=", "="))
                else -> Progress("${names[side]} ${abs(lead)} Up", only("${abs(lead)} Up"))
            }
        }
    }

    /** État du match play après chaque trou, dans l'ordre de jeu ; vide pour un trou non joué. */
    fun matchProgress(g: Game): List<String> = progressDetail(g).map { it.label }

    private fun arrange(g: Game, base: List<String>, leads: List<String>): List<String> =
        layout(g).map { if (it >= 0) base[it] else leads[-it - 1] }

    private fun holeRow(g: Game, h: PlayedHole, progress: Progress): CardRow {
        val winner = holeWinner(g, h.order)
        val cells: List<String>
        val winnerColumn: Int
        if (isResultOnly(g)) {
            cells = g.sides.indices.map { s ->
                when (winner) {
                    s -> "✓"
                    2 -> "="
                    else -> ""
                }
            }
            winnerColumn = if (winner == 0 || winner == 1) winner else -1
        } else {
            cells = g.balls.map { b -> g.score(b.index, h.order)?.toString() ?: "–" }
            winnerColumn = if (winner == 0 || winner == 1) {
                // Colonne de la meilleure balle du camp gagnant.
                g.ballsOf(winner).minByOrNull { g.score(it.index, h.order) ?: Int.MAX_VALUE }?.index ?: -1
            } else -1
        }
        val displayedWinner = if (winnerColumn >= 0) layout(g).indexOf(winnerColumn) else -1
        return CardRow(
            h.number.toString(), h.par?.toString() ?: "", arrange(g, cells, progress.leads),
            displayedWinner, false, progress.label,
        )
    }

    private fun totalRow(g: Game, label: String, tour: Int?): CardRow {
        val holes = g.holes.filter { tour == null || it.tour == tour }
        val par = holes.mapNotNull { it.par }.takeIf { it.size == holes.size }?.sum()?.toString() ?: ""
        return CardRow(label, par, arrange(g, g.balls.map { totalText(g.ballTotals(it.index, tour)) }, g.sides.map { "" }), -1, true)
    }

    // ---- Partage ----

    /** Destinataires disponibles pour l'envoi du résultat. */
    fun emailsOf(g: Game): List<String> = playersOf(g).mapNotNull { it.email }

    fun phonesOf(g: Game): List<String> = playersOf(g).mapNotNull { it.phone }

    private fun playersOf(g: Game): List<Player> = g.sides.flatMap { it.playerIds }.mapNotNull(store::player)

    fun shareText(g: Game, dateText: String): String {
        val lines = mutableListOf("CHCU Score – ${g.courseName}, $dateText", formatLabel(g), "", status(g), "")
        val columns = cardColumns(g)
        scorecard(g).forEach { section ->
            lines += section.title
            section.rows.forEach { row ->
                val label = if (row.isTotal) row.label else "Trou ${row.label}"
                val values = row.cells.mapIndexed { i, v -> columns[i] to v }
                    .filter { it.first.isNotEmpty() }
                    .joinToString(", ") { (name, v) -> "$name $v" }
                lines += if (row.match.isEmpty()) "$label : $values" else "$label : $values · ${row.match}"
            }
            lines += ""
        }
        return lines.joinToString("\n").trimEnd()
    }

    // ---- Sauvegarde ----

    fun exportJson(): String = store.exportJson()

    @Throws(StoreException::class)
    fun importJson(text: String) = change {
        store.importJson(text)
        store.purgeDeletedGames()
    }

    // ---- Utilitaires ----

    private fun totalText(t: Totals): String {
        if (t.holes == 0) return "–"
        val toPar = t.toPar ?: return "${t.strokes}"
        val diff = when {
            toPar == 0 -> "par"
            toPar > 0 -> "+$toPar"
            else -> "−${abs(toPar)}"
        }
        return "${t.strokes} ($diff)"
    }

    private fun formatIndex(v: Double): String {
        val tenths = kotlin.math.round(v * 10).toLong()
        return if (tenths % 10 == 0L) "${tenths / 10}" else "${tenths / 10}.${abs(tenths % 10)}".let {
            if (tenths < 0 && tenths / 10 == 0L) "-$it" else it
        }
    }
}
