package org.chcuscore

import app.cash.sqldelight.driver.native.NativeSqliteDriver
import org.chcuscore.db.GolfDatabase
import platform.Foundation.NSDate
import platform.Foundation.timeIntervalSince1970

/** Base SQLite de l'appli iPhone (fichier chcuscore.db dans le dossier de l'appli). */
fun createIosStore(): GolfStore =
    GolfStore(
        NativeSqliteDriver(GolfDatabase.Schema, "chcuscore.db"),
        clock = { (NSDate().timeIntervalSince1970 * 1000).toLong() },
    )

/** Point d'entrée de l'appli iPhone. */
fun createGolfApp(): GolfApp = GolfApp(createIosStore())
