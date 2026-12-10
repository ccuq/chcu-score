package org.chcuscore

import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import org.chcuscore.db.GolfDatabase
import java.nio.file.Files
import java.util.Properties
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class StoreTest {

    private var counter = 0
    private fun store(url: String = JdbcSqliteDriver.IN_MEMORY) =
        GolfStore(JdbcSqliteDriver(url, Properties(), GolfDatabase.Schema), clock = { 1_000L }, newId = { "id${counter++}" })

    private fun GolfStore.addPlayer(first: String, last: String) =
        savePlayer(Player("", first, last, proposeCode(first, last) ?: error("pas de code")))

    @Test
    fun donneesConserveesEntreDeuxOuvertures() {
        val file = Files.createTempFile("chcuscore", ".db").toFile().apply { delete(); deleteOnExit() }
        val url = "jdbc:sqlite:${file.absolutePath}"
        val s = store(url)
        val a = s.addPlayer("Christophe", "Cuq")
        val b = s.addPlayer("Daniel", "Noël")
        val course = s.saveCourse(Fixtures.compact.copy(id = ""))
        val g = s.startGame(
            course.id, RoundPlan(listOf("R", "J"), startHole = 3), GameMode.MATCH_PLAY,
            listOf(Side(listOf(a.id)), Side(listOf(b.id))),
        )
        s.setScore(g.id, 0, 0, 3)
        s.setScore(g.id, 1, 0, 2)

        val reopened = store(url)
        assertEquals(listOf("CHCU", "DANO"), reopened.activePlayers.map { it.code })
        assertEquals(Fixtures.compact.copy(id = course.id), reopened.course(course.id))
        val game = reopened.games.single()
        assertEquals(g.holes, game.holes)
        assertEquals(2, game.score(1, 0))
        assertEquals("DANO 1 Up · 17 à jouer", game.matchStatus().describe(listOf("CHCU", "DANO")))
    }

    @Test
    fun effacerUnScore() {
        val s = store()
        val a = s.addPlayer("Christophe", "Cuq")
        val course = s.saveCourse(Fixtures.compact.copy(id = ""))
        val g = s.startGame(course.id, RoundPlan(listOf("R")), GameMode.STROKE_PLAY, listOf(Side(listOf(a.id))))
        s.setScore(g.id, 0, 4, 5)
        assertNull(s.setScore(g.id, 0, 4, null).score(0, 4))
    }

    @Test
    fun codeEnDoubleRefuse() {
        val s = store()
        s.addPlayer("Christophe", "Cuq")
        assertEquals("CHCQ", s.proposeCode("Charles", "Cuq"))
        val e = assertFailsWith<StoreException> { s.savePlayer(Player("", "Charles", "Cuq", "CHCU")) }
        assertTrue(e.message!!.contains("déjà utilisé"))
    }

    @Test
    fun modifierUnJoueurGardeSonCode() {
        val s = store()
        val p = s.addPlayer("Christophe", "Cuq")
        val updated = s.savePlayer(p.copy(index = 18.4))
        assertEquals("CHCU", updated.code)
        assertEquals(18.4, s.activePlayers.single().index)
    }

    @Test
    fun joueurEtParcoursUtilisesArchives() {
        val s = store()
        val a = s.addPlayer("Christophe", "Cuq")
        val b = s.addPlayer("Daniel", "Noël")
        val c = s.addPlayer("Paul", "Martin")
        val course = s.saveCourse(Fixtures.compact.copy(id = ""))
        val unused = s.saveCourse(Fixtures.nine.copy(id = ""))
        s.startGame(course.id, RoundPlan(listOf("R")), GameMode.STROKE_PLAY, listOf(Side(listOf(a.id)), Side(listOf(b.id))))
        s.removePlayer(b.id)
        s.removePlayer(c.id)
        assertEquals(listOf("CHCU"), s.activePlayers.map { it.code })
        assertNotNull(s.player(b.id)) // archivé, toujours lisible dans l'historique
        assertNull(s.player(c.id)) // jamais utilisé : supprimé
        s.removeCourse(course.id)
        s.removeCourse(unused.id)
        assertTrue(s.activeCourses.isEmpty())
        assertNotNull(s.course(course.id))
        assertNull(s.course(unused.id))
    }

    @Test
    fun parcoursInvalideRefuse() {
        val s = store()
        assertFailsWith<StoreException> { s.saveCourse(Fixtures.compact.copy(id = "", loops = emptyList())) }
    }

    @Test
    fun supprimerUnePartieLaMasque() {
        val s = store()
        val a = s.addPlayer("Christophe", "Cuq")
        val course = s.saveCourse(Fixtures.compact.copy(id = ""))
        val g = s.startGame(course.id, RoundPlan(listOf("R")), GameMode.STROKE_PLAY, listOf(Side(listOf(a.id))))
        s.setScore(g.id, 0, 0, 3)
        s.removeGame(g.id)
        assertTrue(s.games.isEmpty())
        assertEquals(listOf(g.id), s.deletedGames.map { it.id })
        // Masquée, elle figure dans la sauvegarde avec sa date de suppression.
        val copy = store().apply { importJson(s.exportJson()) }
        assertEquals(s.data, copy.data)
        assertTrue(copy.games.isEmpty())

        val restored = s.restoreGame(g.id)
        assertTrue(!restored.isDeleted)
        assertEquals(3, restored.score(0, 0))
        assertEquals(listOf(g.id), s.games.map { it.id })
        assertTrue(s.deletedGames.isEmpty())
    }

    @Test
    fun partiesSupprimeesEffaceesApresDeuxMois() {
        var now = 1_000L
        val s = GolfStore(JdbcSqliteDriver(JdbcSqliteDriver.IN_MEMORY, Properties(), GolfDatabase.Schema), clock = { now }, newId = { "id${counter++}" })
        val a = s.addPlayer("Christophe", "Cuq")
        val course = s.saveCourse(Fixtures.compact.copy(id = ""))
        val old = s.startGame(course.id, RoundPlan(listOf("R")), GameMode.STROKE_PLAY, listOf(Side(listOf(a.id))))
        val recent = s.startGame(course.id, RoundPlan(listOf("R")), GameMode.STROKE_PLAY, listOf(Side(listOf(a.id))))
        s.setScore(old.id, 0, 0, 4)
        s.removeGame(old.id)
        now += GolfStore.DELETED_RETENTION_MS - 1
        s.removeGame(recent.id)
        assertEquals(0, s.purgeDeletedGames()) // pas encore deux mois
        now += 2
        assertEquals(1, s.purgeDeletedGames())
        assertEquals(listOf(recent.id), s.deletedGames.map { it.id })
        assertEquals(null, s.game(old.id))
    }

    @Test
    fun appliVide() {
        val s = store()
        assertTrue(s.isEmpty)
        s.addPlayer("Christophe", "Cuq")
        assertTrue(!s.isEmpty)
    }

    @Test
    fun exportImport() {
        val s = store()
        val a = s.addPlayer("Christophe", "Cuq")
        val course = s.saveCourse(Fixtures.compact.copy(id = ""))
        val g = s.startGame(course.id, RoundPlan(listOf("R")), GameMode.STROKE_PLAY, listOf(Side(listOf(a.id))))
        s.setScore(g.id, 0, 2, 4)
        val backup = s.exportJson()

        val other = store()
        other.addPlayer("Paul", "Martin") // remplacé par l'import
        other.importJson(backup)
        assertEquals(s.data, other.data)
        assertFailsWith<StoreException> { other.importJson("pas du json") }
        assertEquals(s.data, other.data) // un import raté ne touche à rien
    }

    @Test
    fun resultatDuTrouConserve() {
        val s = store()
        val ids = listOf("Christophe" to "Cuq", "Daniel" to "Noël", "Paul" to "Martin", "Jean-Pierre" to "Martin")
            .map { (f, l) -> s.addPlayer(f, l).id }
        val course = s.saveCourse(Fixtures.compact.copy(id = ""))
        val g = s.startGame(course.id, RoundPlan(listOf("R")), GameMode.MATCH_PLAY,
            listOf(Side(ids.take(2)), Side(ids.drop(2))), PairFormat.SCRAMBLE, ScoringMode.HOLE_RESULT)
        s.setOutcome(g.id, 0, HoleOutcome.SIDE_1)
        s.setOutcome(g.id, 1, HoleOutcome.SIDE_1)
        s.setOutcome(g.id, 1, null)
        assertFailsWith<StoreException> { s.setScore(g.id, 0, 0, 3) }
        val game = s.game(g.id)!!
        assertEquals(listOf(HoleOutcome.SIDE_1) + List<HoleOutcome?>(8) { null }, game.outcomes)
        val copy = store().apply { importJson(s.exportJson()) }
        assertEquals(s.data, copy.data)
    }

    @Test
    fun arreterEtReprendre() {
        val s = store()
        val a = s.addPlayer("Christophe", "Cuq")
        val b = s.addPlayer("Daniel", "Noël")
        val course = s.saveCourse(Fixtures.compact.copy(id = ""))
        val g = s.startGame(course.id, RoundPlan(listOf("R")), GameMode.MATCH_PLAY, listOf(Side(listOf(a.id)), Side(listOf(b.id))))
        s.setScore(g.id, 0, 0, 2)
        s.setScore(g.id, 1, 0, 3)
        val stopped = s.stopGame(g.id)
        assertTrue(stopped.isStopped)
        assertFailsWith<StoreException> { s.setScore(g.id, 0, 1, 3) }
        val copy = store().apply { importJson(s.exportJson()) }
        assertTrue(copy.game(g.id)!!.isStopped)
        val resumed = s.resumeGame(g.id)
        assertTrue(!resumed.isStopped)
        s.setScore(g.id, 0, 1, 3)
    }

    @Test
    fun migrationDepuisLaVersion1() {
        val file = Files.createTempFile("chcuscore-v1", ".db").toFile().apply { delete(); deleteOnExit() }
        val url = "jdbc:sqlite:${file.absolutePath}"
        java.sql.DriverManager.getConnection(url).use { c ->
            val ddl = javaClass.getResource("/schema-v1.sql")!!.readText()
            c.createStatement().use { st ->
                ddl.split(";").filter { it.contains("CREATE") }
                    .forEach { st.executeUpdate(it) }
                st.executeUpdate("INSERT INTO game(id, created_at, course_id, course_name, mode, pair_format, scoring) VALUES ('g1', 5, 'c', 'Club', 'STROKE_PLAY', NULL, 'STROKES')")
                st.executeUpdate("PRAGMA user_version = 1")
            }
        }
        val s = store(url)
        val g = s.game("g1")!!
        assertTrue(!g.isStopped)
        assertTrue(!g.isDeleted)
        assertEquals("Club", g.courseName)
        s.removeGame("g1")
        assertTrue(s.game("g1")!!.isDeleted)
    }
}
