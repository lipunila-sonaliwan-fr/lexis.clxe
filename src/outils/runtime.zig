// CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
//   clxe - construction du runtime partagé (liblexisrt) avec Zig seul, à partir du
//   runtime C pré-transpilé (src/runtime/rtc).
//
//   zig run src/outils/runtime.zig -- [--cibles=linux-x64,...] [--variantes=console,graphique]
//                                     [--sortie=.] [--rtc=src/runtime/rtc] [--zig=chemin]
//
// À lancer depuis le dossier de clxe. Pour chaque cible et variante, le manifeste
// rtc/<cible>-<variante>.txt donne le triple de Zig, les options du C et de l'édition
// des liens, et les fichiers C (rtc/pool/<empreinte>.c ; l'archive rtc/pool.tar.xz est
// décompressée au premier lancement). Zig compile chaque fichier (cache d'objets, en
// parallèle) puis lie : liblexisrt.so (Linux, glibc 2.28), liblexisrt.dylib (macOS 11,
// install_name @rpath), lexisrt.dll + lexisrt.lib (Windows) ; variante graphique :
// liblexisrt-gui.so, liblexisrt-gui.dylib, lexisrt-gui.dll.
// Résultat : <sortie>/runtime/<cible>/<variante>/ et <sortie>/runtime/include/lexisrt.h.

const std = @import("std");
const builtin = @import("builtin");
const Io = std.Io;
const Allocator = std.mem.Allocator;

const toutes_cibles = [_][]const u8{ "linux-x64", "linux-arm64", "macos-x64", "macos-arm64", "windows-x64", "windows-arm64" };
const toutes_variantes = [_][]const u8{ "console", "graphique" };

const Manifeste = struct {
    triple: []const u8 = "",
    cflags: std.ArrayList([]const u8) = .empty,
    ldflags: std.ArrayList([]const u8) = .empty,
    fichiers: std.ArrayList([]const u8) = .empty, // empreintes (pool/<empreinte>.c)
};

fn echec(comptime fmt: []const u8, args: anytype) noreturn {
    std.debug.print("runtime : " ++ fmt ++ "\n", args);
    std.process.exit(1);
}

fn hote() []const u8 {
    const os = switch (builtin.os.tag) {
        .windows => "windows",
        .macos => "macos",
        else => "linux",
    };
    const cpu = if (builtin.cpu.arch == .aarch64) "arm64" else "x64";
    return os ++ "-" ++ cpu;
}

fn existe(io: Io, chemin: []const u8) bool {
    Io.Dir.cwd().access(io, chemin, .{}) catch return false;
    return true;
}

fn lireManifeste(a: Allocator, io: Io, chemin: []const u8) !Manifeste {
    const texte = Io.Dir.cwd().readFileAlloc(io, chemin, a, .unlimited) catch
        echec("manifeste introuvable : {s}", .{chemin});
    var m: Manifeste = .{};
    var lignes = std.mem.splitScalar(u8, texte, '\n');
    while (lignes.next()) |brute| {
        const l = std.mem.trim(u8, brute, " \r\t");
        if (l.len == 0 or l[0] == '#') continue;
        if (std.mem.startsWith(u8, l, "triple:")) {
            m.triple = std.mem.trim(u8, l[7..], " ");
        } else if (std.mem.startsWith(u8, l, "cflags:") or std.mem.startsWith(u8, l, "ldflags:")) {
            const liste = if (l[0] == 'c') &m.cflags else &m.ldflags;
            var mots = std.mem.tokenizeScalar(u8, l[std.mem.indexOfScalar(u8, l, ':').? + 1 ..], ' ');
            while (mots.next()) |w| try liste.append(a, w);
        } else if (std.mem.indexOfScalar(u8, l, ' ')) |p| {
            try m.fichiers.append(a, l[0..p]);
        }
    }
    if (m.triple.len == 0) echec("manifeste sans triple : {s}", .{chemin});
    return m;
}

const Tache = struct { argv: []const []const u8, sortie: []const u8 };

/// Lance les compilations par lots de n processus ; renvoie faux si l'une échoue.
fn executer(io: Io, taches: []const Tache, n: usize) !bool {
    var i: usize = 0;
    var ok = true;
    var enfants: [64]std.process.Child = undefined;
    while (i < taches.len) {
        const lot = @min(n, taches.len - i, enfants.len);
        for (0..lot) |k| {
            enfants[k] = try std.process.spawn(io, .{ .argv = taches[i + k].argv });
        }
        for (0..lot) |k| {
            const t = try enfants[k].wait(io);
            if (!t.success()) {
                ok = false;
                std.debug.print("échec : {s}\n", .{taches[i + k].sortie});
            }
        }
        i += lot;
    }
    return ok;
}

pub fn main(init: std.process.Init) !void {
    const a = init.arena.allocator();
    const io = init.io;
    const cwd = Io.Dir.cwd();

    var cibles: std.ArrayList([]const u8) = .empty;
    var variantes: std.ArrayList([]const u8) = .empty;
    var sortie: []const u8 = ".";
    var rtc: []const u8 = "src/runtime/rtc";
    var zig: []const u8 = "";
    var it = try init.minimal.args.iterateAllocator(a);
    _ = it.skip();
    while (it.next()) |arg| {
        if (std.mem.startsWith(u8, arg, "--cibles=")) {
            var l = std.mem.tokenizeScalar(u8, arg[9..], ',');
            while (l.next()) |c| try cibles.append(a, c);
        } else if (std.mem.startsWith(u8, arg, "--variantes=")) {
            var l = std.mem.tokenizeScalar(u8, arg[12..], ',');
            while (l.next()) |c| try variantes.append(a, c);
        } else if (std.mem.startsWith(u8, arg, "--sortie=")) {
            sortie = arg[9..];
        } else if (std.mem.startsWith(u8, arg, "--rtc=")) {
            rtc = arg[6..];
        } else if (std.mem.startsWith(u8, arg, "--zig=")) {
            zig = arg[6..];
        } else echec("option inconnue : {s}", .{arg});
    }
    if (cibles.items.len == 0) try cibles.appendSlice(a, &toutes_cibles);
    if (variantes.items.len == 0) try variantes.appendSlice(a, &toutes_variantes);

    // Zig : --zig, CLXE_ZIG, zig/<hôte>/zig du dossier de clxe, puis le PATH
    if (zig.len == 0) zig = init.environ_map.get("CLXE_ZIG") orelse "";
    if (zig.len == 0) {
        const exe = if (builtin.os.tag == .windows) "zig.exe" else "zig";
        const local = try std.fs.path.join(a, &.{ "zig", hote(), exe });
        zig = if (existe(io, local)) try cwd.realPathFileAlloc(io, local, a) else "zig";
    }

    // fichiers C : dossier pool/, ou archive pool.tar.xz décompressée une fois
    const pool = try std.fs.path.join(a, &.{ rtc, "pool" });
    if (!existe(io, pool)) {
        const arc = try std.fs.path.join(a, &.{ rtc, "pool.tar.xz" });
        if (!existe(io, arc)) echec("runtime C introuvable : {s} (ni {s})", .{ pool, arc });
        std.debug.print("décompression de {s}...\n", .{arc});
        var f = try cwd.openFile(io, arc, .{});
        defer f.close(io);
        var tampon: [64 * 1024]u8 = undefined;
        var lecteur = f.reader(io, &tampon);
        var xz = try std.compress.xz.Decompress.init(&lecteur.interface, init.gpa, try init.gpa.alloc(u8, 1 << 16));
        defer xz.deinit();
        var dossier = try cwd.createDirPathOpen(io, rtc, .{});
        defer dossier.close(io);
        try std.tar.extract(io, dossier, &xz.reader, .{});
    }
    const include = try std.fs.path.join(a, &.{ rtc, "include" });
    const compat = try std.fs.path.join(a, &.{ rtc, "compat", "darwin" });

    // en-tête du code produit par clxe
    const dinc = try std.fs.path.join(a, &.{ sortie, "runtime", "include" });
    try cwd.createDirPath(io, dinc);
    const h = try std.fs.path.join(a, &.{ rtc, "..", "lexisrt.h" });
    if (existe(io, h)) {
        const texte = try cwd.readFileAlloc(io, h, a, .unlimited);
        try cwd.writeFile(io, .{ .sub_path = try std.fs.path.join(a, &.{ dinc, "lexisrt.h" }), .data = texte });
    }

    const n = std.Thread.getCpuCount() catch 2;
    for (cibles.items) |cn| {
        const os: []const u8 = if (std.mem.startsWith(u8, cn, "linux")) "linux" else if (std.mem.startsWith(u8, cn, "macos")) "macos" else "windows";
        for (variantes.items) |vn| {
            const t0 = Io.Clock.awake.now(io);
            const nm = try std.fmt.allocPrint(a, "{s}-{s}.txt", .{ cn, vn });
            const m = try lireManifeste(a, io, try std.fs.path.join(a, &.{ rtc, nm }));

            var zflags: std.ArrayList([]const u8) = .empty;
            try zflags.appendSlice(a, &.{ "-target", m.triple, "-c", "-w", "-O2" });
            try zflags.appendSlice(a, m.cflags.items);
            try zflags.append(a, try std.fmt.allocPrint(a, "-I{s}", .{include}));
            if (std.mem.eql(u8, os, "linux")) try zflags.append(a, "-fPIC");
            if (std.mem.eql(u8, os, "macos")) try zflags.append(a, try std.fmt.allocPrint(a, "-I{s}", .{compat}));
            var hf = std.hash.Wyhash.init(0);
            for (zflags.items) |f| hf.update(f);
            const cle = hf.final();

            const dobj = try std.fs.path.join(a, &.{ sortie, ".cache-runtime", try std.fmt.allocPrint(a, "{s}-{s}", .{ cn, vn }) });
            try cwd.createDirPath(io, dobj);
            var taches: std.ArrayList(Tache) = .empty;
            var objs: std.ArrayList(u8) = .empty;
            var sources: std.ArrayList([]const u8) = .empty;
            for (m.fichiers.items) |e| try sources.append(a, try std.fmt.allocPrint(a, "{s}/{s}.c", .{ pool, e }));
            if (std.mem.eql(u8, os, "macos")) try sources.append(a, try std.fs.path.join(a, &.{ compat, "wdlx_darwin.c" }));
            for (sources.items) |src| {
                var hs = std.hash.Wyhash.init(cle);
                hs.update(src[std.mem.lastIndexOfAny(u8, src, "/\\").? + 1 ..]);
                const o = try std.fmt.allocPrint(a, "{s}/{x:0>16}.o", .{ dobj, hs.final() });
                try objs.print(a, "\"{s}\"\n", .{o});
                if (!existe(io, o)) {
                    var argv: std.ArrayList([]const u8) = .empty;
                    try argv.appendSlice(a, &.{ zig, "cc" });
                    try argv.appendSlice(a, zflags.items);
                    try argv.appendSlice(a, &.{ "-o", o, src });
                    try taches.append(a, .{ .argv = argv.items, .sortie = o });
                }
            }
            std.debug.print("• {s} {s} : {d} fichiers C, {d} à compiler (Zig, {s})\n", .{ cn, vn, sources.items.len, taches.items.len, m.triple });
            if (!try executer(io, taches.items, n)) echec("échec de la compilation C {s} {s}", .{ cn, vn });

            const dst = try std.fs.path.join(a, &.{ sortie, "runtime", cn, vn });
            try cwd.createDirPath(io, dst);
            const base: []const u8 = if (std.mem.eql(u8, vn, "graphique")) "lexisrt-gui" else "lexisrt";
            const nom = if (std.mem.eql(u8, os, "windows"))
                try std.fmt.allocPrint(a, "{s}.dll", .{base})
            else if (std.mem.eql(u8, os, "macos"))
                try std.fmt.allocPrint(a, "lib{s}.dylib", .{base})
            else
                try std.fmt.allocPrint(a, "lib{s}.so", .{base});
            const rsp = try std.fmt.allocPrint(a, "{s}.rsp", .{dobj});
            try cwd.writeFile(io, .{ .sub_path = rsp, .data = objs.items });
            var l: std.ArrayList([]const u8) = .empty;
            const lib = try std.fs.path.join(a, &.{ dst, nom });
            try l.appendSlice(a, &.{ zig, "cc", "-target", m.triple, "-shared", "-o", lib, try std.fmt.allocPrint(a, "@{s}", .{rsp}), "-s" });
            if (std.mem.eql(u8, os, "linux")) try l.append(a, try std.fmt.allocPrint(a, "-Wl,-soname,{s}", .{nom}));
            if (std.mem.eql(u8, os, "macos")) try l.append(a, try std.fmt.allocPrint(a, "-Wl,-install_name,@rpath/{s}", .{nom}));
            if (std.mem.eql(u8, os, "windows")) try l.append(a, try std.fmt.allocPrint(a, "-Wl,--out-implib,{s}/{s}.lib", .{ dst, base }));
            try l.appendSlice(a, m.ldflags.items);
            const r = try std.process.run(a, io, .{ .argv = l.items });
            if (!r.term.success()) {
                std.debug.print("{s}{s}", .{ r.stdout, r.stderr });
                echec("échec de l'édition des liens {s} {s}", .{ cn, vn });
            }
            const st = try cwd.statFile(io, lib, .{});
            const dt = t0.durationTo(Io.Clock.awake.now(io));
            std.debug.print("  → {s} ({d} Ko, {d} s)\n", .{ lib, st.size / 1024, @divTrunc(dt.toMilliseconds(), 1000) });
        }
    }
}
