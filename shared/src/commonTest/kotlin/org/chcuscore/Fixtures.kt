package org.chcuscore

/** Club de test : boucles de 9 trous Rouge et Jaune (classement de 1 à 9 chacune), tous par 3. */
object Fixtures {
    private val redSi = listOf(3, 7, 1, 5, 9, 2, 6, 8, 4)
    private val yellowSi = listOf(3, 7, 1, 5, 9, 2, 6, 8, 4)

    val red = Loop("R", "Rouge", (1..9).map { Hole(it, 3, redSi[it - 1]) }, Rating(80, 27.0))
    val yellow = Loop("J", "Jaune", (1..9).map { Hole(it, 3, yellowSi[it - 1]) }, Rating(85, 28.5))
    val compact = Course("club", "Compact", CourseLayout.NINE, listOf(red, yellow))

    val nine = Course(
        "nine", "Neuf trous", CourseLayout.NINE,
        listOf(Loop("L", "Boucle", (1..9).map { Hole(it, if (it % 3 == 0) 4 else 3, listOf(3, 7, 1, 9, 5, 2, 8, 4, 6)[it - 1]) })),
    )

    val eighteen = Course(
        "18", "Dix-huit", CourseLayout.EIGHTEEN,
        listOf(
            Loop("A", "Aller", (1..9).map { Hole(it, 4, 2 * it - 1) }),
            Loop("B", "Retour", (10..18).map { Hole(it, 4, 2 * (it - 9)) }),
        ),
        rating18 = Rating(130, 71.2),
    )
}
