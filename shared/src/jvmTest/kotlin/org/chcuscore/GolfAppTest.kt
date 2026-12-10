package org.chcuscore

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

class GolfAppTest {

    private fun app() = GolfApp(createJvmStore(clock = { 0L }))

    private fun GolfApp.addPlayer(first: String, last: String, email: String = "") =
        savePlayer("", first, last, proposeCode(first, last, ""), "", "#336699", email, "")

    /** Club de test : boucles Rouge et Jaune. */
    private fun GolfApp.club(): Course {
        val d = createCourseDraft(0, "Compact")
        addLoop(d)
        d.loops[0].name = "Rouge"
        d.loops[1].name = "Jaune"
        return saveCourse(d)
    }

    private fun Course.ids() = loops.map { it.id }

    @Test
    fun parcoursParDefautEnregistrable() {
        val a = app()
        listOf(0, 1).forEach { kind ->
            val d = a.createCourseDraft(kind, "P$kind")
            assertEquals(emptyList(), a.draftErrors(d))
            a.saveCourse(d)
        }
        assertEquals(2, a.courses().size)
    }

    @Test
    fun brouillonAvecClassementEnDouble() {
        val a = app()
        val d = a.createCourseDraft(0, "Compact")
        d.loops[0].holes[1].strokeIndex = 1
        assertTrue(a.draftErrors(d).any { it.contains("plusieurs trous") })
        assertFailsWith<StoreException> { a.saveCourse(d) }
    }

    @Test
    fun modifierUnParcoursConserveLesValeurs() {
        val a = app()
        val d = a.createCourseDraft(0, "Compact")
        d.loops[0].slopeText = "80"
        d.loops[0].sssText = "27,5"
        d.loops[0].holes[2].par = 0
        val c = a.saveCourse(d)
        val again = a.editCourseDraft(c)
        assertEquals("80", again.loops[0].slopeText)
        assertEquals("27.5", again.loops[0].sssText)
        assertEquals(0, again.loops[0].holes[2].par)
    }

    @Test
    fun etatDuMatchACoteDuCampQuiMene() {
        val a = app()
        val ch = a.addPlayer("Christophe", "Cuq")
        val da = a.addPlayer("Daniel", "Noël")
        val c = a.club()
        // Une seule boucle : 9 trous.
        var g = a.startGame(c.id, c.ids().take(1), 1, true, listOf(ch.id), listOf(da.id), 0, true, 0L)
        assertEquals(listOf("", ""), a.sideLeadTexts(g))
        assertEquals(-1, a.leadingSide(g))
        assertEquals("9 trous à jouer", a.remainingText(g))
        g = a.setOutcome(g.id, 0, 2) // partagé
        assertEquals(listOf("=", "="), a.sideLeadTexts(g))
        assertEquals(-1, a.leadingSide(g))
        g = a.setOutcome(g.id, 1, 1)
        assertEquals(listOf("", "1 Up"), a.sideLeadTexts(g))
        assertEquals(1, a.leadingSide(g))
        assertEquals("7 trous à jouer", a.remainingText(g))
        // DANO gagne les trous 3 à 6 : 5 Up avec 3 trous à jouer, le match est joué (5 & 3).
        (2..5).forEach { g = a.setOutcome(g.id, it, 1) }
        assertEquals(listOf("", "5 & 3"), a.sideLeadTexts(g))
        assertEquals(1, a.leadingSide(g))
        assertEquals("", a.remainingText(g))
    }

    @Test
    fun pasDEtatDuMatchEnStrokePlay() {
        val a = app()
        val ids = listOf("Christophe" to "Cuq", "Daniel" to "Noël").map { (f, l) -> a.addPlayer(f, l).id }
        val c = a.club()
        var g = a.startGame(c.id, c.ids().take(1), 1, false, ids, emptyList(), 0, false, 0L)
        g = a.setScore(g.id, 0, 0, 2)
        g = a.setScore(g.id, 1, 0, 4)
        assertEquals(listOf("", ""), a.sideLeadTexts(g))
        assertEquals(-1, a.leadingSide(g))
        assertEquals("", a.remainingText(g))
    }

    @Test
    fun partieMatchPlayEtCarte() {
        val a = app()
        val ch = a.addPlayer("Christophe", "Cuq", "c@example.org")
        val da = a.addPlayer("Daniel", "Noël")
        val c = a.club()
        assertEquals((1..9).toList(), a.startHoleOptions(c.id, c.ids()))
        var g = a.startGame(c.id, c.ids(), 3, true, listOf(ch.id), listOf(da.id), 0, false, 0L)
        assertEquals("Trou 3 · Rouge", a.holeTitle(g, 0))
        assertEquals("Trou 3 · Jaune", a.holeTitle(g, 9))
        assertEquals("1/18 · tour 1 · par 3", a.holeSubtitle(g, 0))
        g = a.setScore(g.id, 0, 0, 2)
        g = a.setScore(g.id, 1, 0, 3)
        assertEquals("CHCU gagne le trou", a.holeResultText(g, 0))
        assertEquals("CHCU 1 Up · 17 à jouer", a.status(g))
        assertEquals(listOf("2 (−1)", "3 (par)"), a.sideTotalTexts(g))
        val card = a.scorecard(g)
        assertEquals(3, card.size) // deux tours + total partie
        assertEquals(0, card[0].rows[0].winnerColumn)
        assertEquals(listOf("c@example.org"), a.emailsOf(g))
        assertTrue(a.shareText(g, "29/11/2026").contains("CHCU 1 Up"))
        assertEquals("Match play · 18 trous (Rouge + Jaune) · départ du 3", a.formatLabel(g))
    }

    @Test
    fun scrambleAuResultat() {
        val a = app()
        val ids = listOf("Christophe" to "Cuq", "Daniel" to "Noël", "Paul" to "Martin", "Jean-Pierre" to "Martin")
            .map { (f, l) -> a.addPlayer(f, l).id }
        val c = a.club()
        var g = a.startGame(c.id, c.ids().take(1), 1, true, ids.take(2), ids.drop(2), 1, true, 0L)
        assertEquals(listOf("CHCU & DANO", "", "PAMA & JPMA", ""), a.cardColumns(g))
        assertEquals(listOf(1, 3), a.leadColumns(g))
        g = a.setOutcome(g.id, 0, 1)
        assertEquals("PAMA & JPMA 1 Up · 8 à jouer", a.status(g))
        assertEquals(listOf("", "", "✓", "1 Up"), a.scorecard(g)[0].rows[0].cells)
        g = a.setOutcome(g.id, 0, -1)
        assertEquals(-1, a.outcomeValue(g, 0))
    }

    @Test
    fun strokePlayAPlusieurs() {
        val a = app()
        val ids = listOf("Christophe" to "Cuq", "Daniel" to "Noël", "Paul" to "Martin").map { (f, l) -> a.addPlayer(f, l).id }
        val c = a.club()
        var g = a.startGame(c.id, c.ids().drop(1), 1, false, ids, emptyList(), 0, false, 0L)
        g = a.setScore(g.id, 0, 0, 4)
        g = a.setScore(g.id, 1, 0, 2)
        g = a.setScore(g.id, 2, 0, 3)
        assertEquals("1. DANO 2 (−1) · 2. PAMA 3 (par) · 3. CHCU 4 (+1)", a.status(g))
    }

    @Test
    fun revisionIncrementee() {
        val a = app()
        val before = a.revision
        a.addPlayer("Christophe", "Cuq")
        assertTrue(a.revision > before)
    }

    @Test
    fun indexSaisi() {
        val a = app()
        val p = a.savePlayer("", "Christophe", "Cuq", "CHCU", "18,4", "#000000", "", "")
        assertEquals("18.4", a.indexText(p))
        assertFailsWith<StoreException> { a.savePlayer("", "Paul", "Martin", "PAMA", "abc", "#000000", "", "") }
    }

    @Test
    fun ajouterEtRetirerDesBoucles() {
        val a = app()
        val d = a.createCourseDraft(0, "Club")
        repeat(3) { a.addLoop(d) }
        listOf("Rouge", "Jaune", "Blanc", "Vert").forEachIndexed { i, n -> d.loops[i].name = n }
        a.removeLoop(d, 3)
        assertEquals(listOf("Rouge", "Jaune", "Blanc"), d.loops.map { it.name })
        repeat(5) { a.removeLoop(d, 0) }
        assertEquals(1, d.loops.size)
        val c = a.saveCourse(d)
        assertEquals("9 trous", a.courseSummary(c))
        assertTrue(a.usesLoopSelectors(c))
    }

    @Test
    fun statutDunePartieArretee() {
        val a = app()
        val ch = a.addPlayer("Christophe", "Cuq")
        val da = a.addPlayer("Daniel", "Noël")
        val c = a.club()
        var g = a.startGame(c.id, c.ids(), 1, true, listOf(ch.id), listOf(da.id), 0, false, 0L)
        g = a.setScore(g.id, 0, 0, 2)
        g = a.setScore(g.id, 1, 0, 3)
        g = a.stopGame(g.id)
        assertEquals("Terminée · CHCU 1 Up après 1 trou", a.status(g))
        assertTrue(a.isFinished(g))
        g = a.resumeGame(g.id)
        assertEquals("CHCU 1 Up · 17 à jouer", a.status(g))
    }

    @Test
    fun dixHuitTrousRetourPuisAller() {
        val a = app()
        val p = a.addPlayer("Christophe", "Cuq")
        val c = a.saveCourse(a.createCourseDraft(1, "Dix-huit"))
        val choices = a.roundChoices(c)
        assertEquals(4, choices.size)
        val tours = choices[1].tours
        assertEquals(10, a.defaultStartHole(c.id, tours))
        val g = a.startGame(c.id, tours, 10, false, listOf(p.id), emptyList(), 0, false, 0L)
        assertEquals((10..18).toList() + (1..9).toList(), g.holes.map { it.number })
        assertEquals("Trou 10 · Retour", a.holeTitle(g, 0))
        assertEquals("Trou 1 · Aller", a.holeTitle(g, 9))
        assertEquals(listOf(0, 1), g.holes.map { it.tour }.distinct())
        assertTrue(a.formatLabel(g).contains("Retour + Aller"))
    }

    @Test
    fun dateDeLaPartie() {
        val a = app()
        val p = a.addPlayer("Christophe", "Cuq")
        val c = a.club()
        val g = a.startGame(c.id, c.ids().take(1), 1, false, listOf(p.id), emptyList(), 0, false, 1_700_000_000_000L)
        assertEquals(1_700_000_000_000L, g.createdAt)
        val moved = a.setGameDate(g.id, 1_800_000_000_000L)
        assertEquals(1_800_000_000_000L, moved.createdAt)
        val now = a.startGame(c.id, c.ids().take(1), 1, false, listOf(p.id), emptyList(), 0, false, 0L)
        assertEquals(0L, now.createdAt) // horloge de test
        assertEquals(listOf(moved.id, now.id), a.games().map { it.id })
    }

    @Test
    fun partieCompleteTermineeGardeSonResultat() {
        val a = app()
        val ch = a.addPlayer("Christophe", "Cuq")
        val da = a.addPlayer("Daniel", "Noël")
        val c = a.club()
        var g = a.startGame(c.id, c.ids().take(1), 1, true, listOf(ch.id), listOf(da.id), 0, false, 0L)
        repeat(9) { h -> g = a.setScore(g.id, 0, h, 3); g = a.setScore(g.id, 1, h, 3) }
        g = a.stopGame(g.id)
        assertEquals("Match nul", a.status(g))
    }

    @Test
    fun matchJoueAvantLaFin() {
        val a = app()
        val ch = a.addPlayer("Christophe", "Cuq")
        val da = a.addPlayer("Daniel", "Noël")
        val c = a.club()
        var g = a.startGame(c.id, c.ids().take(1), 1, true, listOf(ch.id), listOf(da.id), 0, false, 0L)
        repeat(4) { h -> g = a.setScore(g.id, 0, h, 2); g = a.setScore(g.id, 1, h, 3) }
        assertTrue(!a.isMatchDecided(g)) // 4 Up, 5 à jouer
        g = a.setScore(g.id, 0, 4, 2); g = a.setScore(g.id, 1, 4, 3)
        assertTrue(a.isMatchDecided(g)) // 5 & 4
        // Hors match : on continue à noter les coups.
        g = a.setScore(g.id, 0, 5, 4)
        g = a.stopGame(g.id)
        assertEquals("CHCU gagne 5 & 4", a.status(g))
    }

    @Test
    fun etatDuMatchApresChaqueTrou() {
        val a = app()
        val ch = a.addPlayer("Christophe", "Cuq")
        val da = a.addPlayer("Daniel", "Noël")
        val c = a.club()
        var g = a.startGame(c.id, c.ids().take(1), 1, true, listOf(ch.id), listOf(da.id), 0, false, 0L)
        val coups = listOf(2 to 3, 3 to 3, 4 to 3, 2 to 3, 2 to 3, 2 to 3, 2 to 3, 3 to 2)
        coups.forEachIndexed { h, (x, y) -> g = a.setScore(g.id, 0, h, x); g = a.setScore(g.id, 1, h, y) }
        assertEquals(
            listOf("CHCU 1 Up", "CHCU 1 Up", "Égalité", "CHCU 1 Up", "CHCU 2 Up", "CHCU 3 Up",
                "CHCU gagne 4 & 2", "Hors match", ""),
            a.matchProgress(g),
        )
        assertEquals("CHCU 1 Up", a.scorecard(g)[0].rows[0].match)
        val rows = a.scorecard(g)[0].rows
        assertEquals(listOf("2", "1 Up", "3", ""), rows[0].cells)
        assertEquals(listOf("4", "=", "3", "="), rows[2].cells)
        assertEquals(listOf("2", "4 & 2", "3", ""), rows[6].cells)
        assertEquals(listOf("3", "", "2", ""), rows[7].cells) // hors match
        assertEquals(0, rows[0].winnerColumn)
        assertEquals(2, rows[7].winnerColumn)
        assertTrue(a.shareText(g, "29/11/2026").contains("Trou 1 : CHCU 2, DANO 3 · CHCU 1 Up"))
    }
}
