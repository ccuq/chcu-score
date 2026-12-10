package org.chcuscore

import app.cash.sqldelight.db.SqlDriver
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import org.chcuscore.db.GolfDatabase
import kotlin.uuid.ExperimentalUuidApi
import kotlin.uuid.Uuid
import org.chcuscore.db.Course as CourseRow
import org.chcuscore.db.Course_loop as LoopRow
import org.chcuscore.db.Game as GameRow
import org.chcuscore.db.Game_hole as GameHoleRow
import org.chcuscore.db.Game_side as GameSideRow
import org.chcuscore.db.Hole as HoleRow
import org.chcuscore.db.Player as PlayerRow

/** Ensemble des données de l'appli ; c'est le format du fichier d'export/import (JSON). */
@Serializable
data class AppData(
    val version: Int = 1,
    val players: List<Player> = emptyList(),
    val courses: List<Course> = emptyList(),
    val games: List<Game> = emptyList(),
)

class StoreException(message: String) : Exception(message)

/**
 * Point d'accès unique aux données, stockées dans une base SQLite.
 * Les joueurs et parcours déjà utilisés dans une partie sont archivés au lieu d'être supprimés,
 * pour que l'historique reste lisible.
 */
@OptIn(ExperimentalUuidApi::class)
class GolfStore(
    driver: SqlDriver,
    private val clock: () -> Long,
    private val newId: () -> String = { Uuid.random().toString() },
) {
    private val db = GolfDatabase(driver)
    private val q = db.golfQueries

    /** Données en mémoire, relues après chaque modification (volumes faibles). */
    var data: AppData = loadAll()
        private set

    private fun refresh() { data = loadAll() }

    // ---- Lecture ----

    private fun loadAll(): AppData {
        val players = q.allPlayers().executeAsList().map { it.toPlayer() }

        val holesByLoop = q.allHoles().executeAsList().groupBy { it.course_id to it.loop_id }
        val loopsByCourse = q.allLoops().executeAsList().groupBy { it.course_id }
        val courses = q.allCourses().executeAsList().map { c ->
            c.toCourse(loopsByCourse[c.id].orEmpty().map { l -> l.toLoop(holesByLoop[c.id to l.id].orEmpty()) })
        }

        val holesByGame = q.allGameHoles().executeAsList().groupBy { it.game_id }
        val sidesByGame = q.allGameSides().executeAsList().groupBy { it.game_id }
        val scoresByGame = q.allScores().executeAsList().groupBy { it.game_id }
        val outcomesByGame = q.allOutcomes().executeAsList().groupBy { it.game_id }
        val games = q.allGames().executeAsList().map { g ->
            val holes = holesByGame[g.id].orEmpty().map { it.toPlayedHole() }
            val sides = sidesByGame[g.id].orEmpty().groupBy { it.side_index }.entries.sortedBy { it.key }
                .map { (_, rows) -> Side(rows.sortedBy { it.position }.map { it.player_id }) }
            val draft = Game(
                g.id, g.created_at, g.course_id, g.course_name, holes, GameMode.valueOf(g.mode), sides,
                g.pair_format?.let(PairFormat::valueOf), emptyList(), ScoringMode.valueOf(g.scoring),
                stoppedAt = g.stopped_at,
                deletedAt = g.deleted_at,
            )
            if (draft.scoring == ScoringMode.HOLE_RESULT) {
                val outcomes = MutableList<HoleOutcome?>(holes.size) { null }
                outcomesByGame[g.id].orEmpty().forEach { o ->
                    if (o.hole_order.toInt() in outcomes.indices) outcomes[o.hole_order.toInt()] = HoleOutcome.valueOf(o.outcome)
                }
                return@map draft.copy(outcomes = outcomes)
            }
            val strokes = draft.balls.map { MutableList<Int?>(holes.size) { null } }
            scoresByGame[g.id].orEmpty().forEach { s ->
                strokes.getOrNull(s.ball_index.toInt())?.let { row ->
                    if (s.hole_order.toInt() in row.indices) row[s.hole_order.toInt()] = s.strokes.toInt()
                }
            }
            draft.copy(strokes = strokes)
        }
        return AppData(players = players, courses = courses, games = games)
    }

    // ---- Joueurs ----

    val activePlayers: List<Player>
        get() = data.players.filterNot { it.archived }.sortedBy { it.code }

    fun player(id: String): Player? = data.players.firstOrNull { it.id == id }

    private fun takenCodes(exceptId: String? = null): Set<String> =
        data.players.filter { it.id != exceptId }.map { it.code }.toSet()

    /** Code proposé pour un joueur, ou null s'il faut le saisir à la main. */
    fun proposeCode(firstName: String, lastName: String, exceptId: String? = null): String? =
        PlayerCodes.propose(firstName, lastName, takenCodes(exceptId))

    /** Crée le joueur (id vide) ou met à jour celui qui porte cet id. */
    @Throws(StoreException::class)
    fun savePlayer(player: Player): Player {
        val code = PlayerCodes.letters(player.code)
        PlayerCodes.check(code, takenCodes(player.id.ifEmpty { null }))?.let { throw StoreException(it) }
        if (player.firstName.isBlank() && player.lastName.isBlank()) throw StoreException("Indiquez au moins un prénom ou un nom.")
        val saved = player.copy(id = player.id.ifEmpty { newId() }, code = code)
        q.upsertPlayer(saved.toRow())
        refresh()
        return saved
    }

    fun removePlayer(id: String) {
        if (q.playerIsUsed(id).executeAsOne() > 0) q.archivePlayer(id) else q.deletePlayer(id)
        refresh()
    }

    // ---- Parcours ----

    val activeCourses: List<Course>
        get() = data.courses.filterNot { it.archived }.sortedBy { it.name }

    fun course(id: String): Course? = data.courses.firstOrNull { it.id == id }

    @Throws(StoreException::class)
    fun saveCourse(course: Course): Course {
        course.validate().firstOrNull()?.let { throw StoreException(it) }
        val saved = course.copy(id = course.id.ifEmpty { newId() })
        q.transaction { writeCourse(saved) }
        refresh()
        return saved
    }

    private fun writeCourse(c: Course) {
        q.deleteCourseHoles(c.id)
        q.deleteCourseLoops(c.id)
        q.upsertCourse(CourseRow(c.id, c.name, c.layout.name, c.rating18.slope?.toLong(), c.rating18.sss, c.archived.toLong()))
        c.loops.forEachIndexed { i, l ->
            q.insertLoop(LoopRow(l.id, c.id, i.toLong(), l.name, l.rating.slope?.toLong(), l.rating.sss))
            l.holes.forEach { h -> q.insertHole(HoleRow(c.id, l.id, h.number.toLong(), h.par?.toLong(), h.strokeIndex.toLong())) }
        }
    }

    fun removeCourse(id: String) {
        q.transaction {
            if (q.courseIsUsed(id).executeAsOne() > 0) {
                q.archiveCourse(id)
            } else {
                q.deleteCourseHoles(id)
                q.deleteCourseLoops(id)
                q.deleteCourse(id)
            }
        }
        refresh()
    }

    // ---- Parties ----

    /** Parties non supprimées, les plus récentes d'abord. */
    val games: List<Game> get() = data.games.filterNot { it.isDeleted }

    /** Parties supprimées, encore rétablissables, les plus récemment supprimées d'abord. */
    val deletedGames: List<Game> get() = data.games.filter { it.isDeleted }.sortedByDescending { it.deletedAt }

    fun game(id: String): Game? = data.games.firstOrNull { it.id == id }

    @Throws(StoreException::class)
    fun startGame(
        courseId: String,
        plan: RoundPlan,
        mode: GameMode,
        sides: List<Side>,
        pairFormat: PairFormat? = null,
        scoring: ScoringMode = ScoringMode.STROKES,
        /** Date et heure de la partie (ms depuis 1970) ; null = maintenant. */
        playedAt: Long? = null,
    ): Game {
        val course = course(courseId) ?: throw StoreException("Parcours introuvable.")
        val game = try {
            Game.create(newId(), playedAt ?: clock(), course, plan, mode, sides, pairFormat, scoring)
        } catch (e: IllegalArgumentException) {
            throw StoreException(e.message ?: "Composition de partie invalide.")
        }
        q.transaction { writeGame(game) }
        refresh()
        return game
    }

    private fun writeGame(g: Game) {
        q.insertGame(GameRow(g.id, g.createdAt, g.courseId, g.courseName, g.mode.name, g.pairFormat?.name, g.scoring.name, g.stoppedAt, g.deletedAt))
        g.holes.forEach { h ->
            q.insertGameHole(
                GameHoleRow(g.id, h.order.toLong(), h.tour.toLong(), h.loopId, h.loopName, h.number.toLong(), h.par?.toLong(), h.strokeIndex.toLong()),
            )
        }
        g.sides.forEachIndexed { s, side ->
            side.playerIds.forEachIndexed { p, playerId -> q.insertGameSide(GameSideRow(g.id, s.toLong(), p.toLong(), playerId)) }
        }
        g.strokes.forEachIndexed { b, row ->
            row.forEachIndexed { h, v -> if (v != null) q.upsertScore(g.id, b.toLong(), h.toLong(), v.toLong()) }
        }
        g.outcomes.forEachIndexed { h, o -> if (o != null) q.upsertOutcome(g.id, h.toLong(), o.name) }
    }

    @Throws(StoreException::class)
    fun setScore(gameId: String, ball: Int, hole: Int, value: Int?): Game {
        val game = game(gameId) ?: throw StoreException("Partie introuvable.")
        if (game.isStopped) throw StoreException("Cette partie est terminée.")
        if (game.scoring != ScoringMode.STROKES) throw StoreException("Cette partie se note au résultat du trou.")
        if (ball !in game.balls.indices || hole !in game.holes.indices) throw StoreException("Trou ou balle inconnus.")
        if (value == null) q.deleteScore(gameId, ball.toLong(), hole.toLong())
        else q.upsertScore(gameId, ball.toLong(), hole.toLong(), value.toLong())
        refresh()
        return game(gameId)!!
    }

    /** Note le résultat d'un trou (mode HOLE_RESULT) ; null efface la saisie. */
    @Throws(StoreException::class)
    fun setOutcome(gameId: String, hole: Int, value: HoleOutcome?): Game {
        val game = game(gameId) ?: throw StoreException("Partie introuvable.")
        if (game.isStopped) throw StoreException("Cette partie est terminée.")
        if (game.scoring != ScoringMode.HOLE_RESULT) throw StoreException("Cette partie se note en nombre de coups.")
        if (hole !in game.holes.indices) throw StoreException("Trou inconnu.")
        if (value == null) q.deleteOutcome(gameId, hole.toLong()) else q.upsertOutcome(gameId, hole.toLong(), value.name)
        refresh()
        return game(gameId)!!
    }

    /** Change la date et l'heure de la partie. */
    @Throws(StoreException::class)
    fun setGameDate(id: String, playedAt: Long): Game {
        game(id) ?: throw StoreException("Partie introuvable.")
        q.setGameDate(playedAt, id)
        refresh()
        return game(id)!!
    }

    /** Arrête la partie avant la fin : le résultat est figé aux trous joués. */
    @Throws(StoreException::class)
    fun stopGame(id: String): Game {
        game(id) ?: throw StoreException("Partie introuvable.")
        q.setGameStopped(clock(), id)
        refresh()
        return game(id)!!
    }

    /** Annule l'arrêt : la saisie redevient possible. */
    @Throws(StoreException::class)
    fun resumeGame(id: String): Game {
        game(id) ?: throw StoreException("Partie introuvable.")
        q.setGameStopped(null, id)
        refresh()
        return game(id)!!
    }

    /** Supprime la partie : elle est masquée, puis effacée par [purgeDeletedGames] après [DELETED_RETENTION_MS]. */
    fun removeGame(id: String) {
        q.setGameDeleted(clock(), id)
        refresh()
    }

    /** Rétablit une partie supprimée. */
    @Throws(StoreException::class)
    fun restoreGame(id: String): Game {
        game(id) ?: throw StoreException("Partie introuvable.")
        q.setGameDeleted(null, id)
        refresh()
        return game(id)!!
    }

    /** Efface définitivement les parties supprimées depuis plus de deux mois ; renvoie leur nombre. */
    fun purgeDeletedGames(): Int {
        val expired = q.expiredGames(clock() - DELETED_RETENTION_MS).executeAsList()
        if (expired.isEmpty()) return 0
        q.transaction { expired.forEach(::eraseGame) }
        refresh()
        return expired.size
    }

    private fun eraseGame(id: String) {
        q.deleteGameOutcomes(id)
        q.deleteGameScores(id)
        q.deleteGameSides(id)
        q.deleteGameHoles(id)
        q.deleteGame(id)
    }

    /** Vrai si l'appli ne contient encore aucune donnée (ni joueur, ni parcours, ni partie). */
    val isEmpty: Boolean get() = data.players.isEmpty() && data.courses.isEmpty() && data.games.isEmpty()

    /** Nom d'un camp pour l'affichage : codes des joueurs (« CHCU & DANO »). */
    fun sideName(side: Side): String = side.playerIds.joinToString(" & ") { player(it)?.code ?: "?" }

    // ---- Export / import ----

    fun exportJson(): String = json.encodeToString(AppData.serializer(), data)

    /** Remplace toutes les données par celles du fichier importé. */
    @Throws(StoreException::class)
    fun importJson(text: String) {
        val imported = try {
            json.decodeFromString<AppData>(text)
        } catch (e: Exception) {
            throw StoreException("Fichier de sauvegarde illisible.")
        }
        q.transaction {
            q.clearScores(); q.clearOutcomes(); q.clearGameSides(); q.clearGameHoles(); q.clearGames()
            q.clearHoles(); q.clearLoops(); q.clearCourses(); q.clearPlayers()
            imported.players.forEach { q.upsertPlayer(it.toRow()) }
            imported.courses.forEach(::writeCourse)
            imported.games.forEach(::writeGame)
        }
        refresh()
    }

    companion object {
        /** Durée pendant laquelle une partie supprimée reste rétablissable : 60 jours. */
        const val DELETED_RETENTION_MS: Long = 60L * 24 * 3600 * 1000

        val json = Json {
            ignoreUnknownKeys = true
            encodeDefaults = true
            prettyPrint = true
        }
    }
}

private fun Boolean.toLong() = if (this) 1L else 0L

private fun PlayerRow.toPlayer() =
    Player(id, first_name, last_name, code, hcp_index, color, email, phone, archived != 0L)

private fun Player.toRow() =
    PlayerRow(id, firstName, lastName, code, index, colorHex, email, phone, archived.toLong())

private fun CourseRow.toCourse(loops: List<Loop>): Course {
    val parsed = CourseLayout.parse(layout)
    // Anciens parcours « 9+9 » (classement de 1 à 18 sur deux boucles) : reclassement de 1 à 9 par boucle.
    val fixed = if (parsed == CourseLayout.NINE) loops.map { l ->
        if (l.holes.all { it.strokeIndex in 1..9 }) l
        else {
            val rank = l.holes.sortedBy { it.strokeIndex }.mapIndexed { i, h -> h.number to i + 1 }.toMap()
            l.copy(holes = l.holes.map { it.copy(strokeIndex = rank.getValue(it.number)) })
        }
    } else loops
    return Course(id, name, parsed, fixed, Rating(slope18?.toInt(), sss18), archived != 0L)
}

private fun LoopRow.toLoop(holes: List<HoleRow>) =
    Loop(id, name, holes.map { Hole(it.number.toInt(), it.par?.toInt(), it.stroke_index.toInt()) }, Rating(slope?.toInt(), sss))

private fun GameHoleRow.toPlayedHole() =
    PlayedHole(hole_order.toInt(), tour.toInt(), loop_id, loop_name, number.toInt(), par?.toInt(), stroke_index.toInt())
