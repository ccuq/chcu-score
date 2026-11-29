-- Schéma de la version 1 de la base, pour tester les migrations.
CREATE TABLE player (
    id TEXT NOT NULL PRIMARY KEY,
    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,
    code TEXT NOT NULL UNIQUE,
    hcp_index REAL,
    color TEXT NOT NULL,
    email TEXT,
    phone TEXT,
    archived INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE course (
    id TEXT NOT NULL PRIMARY KEY,
    name TEXT NOT NULL,
    layout TEXT NOT NULL,
    slope18 INTEGER,
    sss18 REAL,
    archived INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE course_loop (
    id TEXT NOT NULL,
    course_id TEXT NOT NULL REFERENCES course(id),
    position INTEGER NOT NULL,
    name TEXT NOT NULL,
    slope INTEGER,
    sss REAL,
    PRIMARY KEY (course_id, id)
);

CREATE TABLE hole (
    course_id TEXT NOT NULL,
    loop_id TEXT NOT NULL,
    number INTEGER NOT NULL,
    par INTEGER,
    stroke_index INTEGER NOT NULL,
    PRIMARY KEY (course_id, loop_id, number)
);

CREATE TABLE game (
    id TEXT NOT NULL PRIMARY KEY,
    created_at INTEGER NOT NULL,
    course_id TEXT NOT NULL,
    course_name TEXT NOT NULL,
    mode TEXT NOT NULL,
    pair_format TEXT,
    scoring TEXT NOT NULL DEFAULT 'STROKES'
);

CREATE TABLE game_hole (
    game_id TEXT NOT NULL REFERENCES game(id),
    hole_order INTEGER NOT NULL,
    tour INTEGER NOT NULL,
    loop_id TEXT NOT NULL,
    loop_name TEXT NOT NULL,
    number INTEGER NOT NULL,
    par INTEGER,
    stroke_index INTEGER NOT NULL,
    PRIMARY KEY (game_id, hole_order)
);

CREATE TABLE game_side (
    game_id TEXT NOT NULL REFERENCES game(id),
    side_index INTEGER NOT NULL,
    position INTEGER NOT NULL,
    player_id TEXT NOT NULL,
    PRIMARY KEY (game_id, side_index, position)
);

CREATE TABLE score (
    game_id TEXT NOT NULL REFERENCES game(id),
    ball_index INTEGER NOT NULL,
    hole_order INTEGER NOT NULL,
    strokes INTEGER NOT NULL,
    PRIMARY KEY (game_id, ball_index, hole_order)
);

CREATE TABLE hole_outcome (
    game_id TEXT NOT NULL REFERENCES game(id),
    hole_order INTEGER NOT NULL,
    outcome TEXT NOT NULL,
    PRIMARY KEY (game_id, hole_order)
);

CREATE INDEX game_side_player ON game_side(player_id);

CREATE INDEX game_course ON game(course_id);
