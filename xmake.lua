set_languages("c++20")
set_version("1.1.7")

-- Termux/Android: xmake may resolve system fmt/spdlog/abseil whose include
-- dir is $PREFIX/include. Added as `-isystem`, that dir shadows libc++'s
-- C wrappers (<string.h>, <math.h>, ...). Treat external package headers as
-- normal `-I` so the compiler keeps its own libc++ search order.
if os.getenv("PREFIX") then
    set_policy("package.include_external_headers", false)
end

-- MSVC has no gcov runtime, so only add the coverage mode where it can work.
if is_plat("windows") then
    add_rules("mode.debug", "mode.release")
else
    add_rules("mode.debug", "mode.release", "mode.coverage")
end

add_repositories("local-repo", "$(projectdir)/packages")
add_requires("doctest", "fmt", "spdlog")

-- ---------------------------------------------------------------------------
-- Options (mirror the CMake configuration)
-- ---------------------------------------------------------------------------
option("tests")
    set_default(true)
    set_showmenu(true)
    set_description("Build the doctest suite")

option("benchmarks")
    set_default(false)
    set_showmenu(true)
    set_description("Build the nanobench micro-benchmarks")

if is_mode("coverage") and is_plat("windows") then
    print("warning: coverage mode requires GCC/Clang (gcov); MSVC builds will not be instrumented")
end

if is_plat("linux") then
    set_warnings("all")
    add_cxflags("-Wconversion", {force = true})
    -- Termux/Android ships its libc++ headers under $PREFIX
    local prefix = os.getenv("PREFIX")
    if prefix then
        add_cxflags("-Wno-unused-command-line-argument", {force = true})
        add_sysincludedirs(prefix .. "/include/c++/v1", {public = true})
    end
elseif is_plat("windows") then
    add_cxflags("/utf-8 /W4 /WX /wd4702", {force = true})
end

-- ---------------------------------------------------------------------------
-- Library target
-- ---------------------------------------------------------------------------
target("Fractions")
    set_kind("static")
    add_files("source/*.cpp")
    add_headerfiles("include/(fractions/**.hpp)")
    add_includedirs("include", {public = true})
    add_rules("utils.install.cmake_importfiles")

-- rapidcheck is optionally provided by a CMake build (build_test first, then build)
function add_optional_rapidcheck()
    local rapidcheck_dir = path.join(os.projectdir(), "build_test", "_deps", "rapidcheck-src")
    local rapidcheck_lib_dir = path.join(os.projectdir(), "build_test", "_deps", "rapidcheck-build")
    if is_plat("windows") then
        rapidcheck_lib_dir = path.join(rapidcheck_lib_dir, "Release")
    end

    if not os.isdir(rapidcheck_dir) then
        rapidcheck_dir = path.join(os.projectdir(), "build", "_deps", "rapidcheck-src")
        rapidcheck_lib_dir = path.join(os.projectdir(), "build", "_deps", "rapidcheck-build")
        if is_plat("windows") then
            rapidcheck_lib_dir = path.join(rapidcheck_lib_dir, "Release")
        end
    end

    if os.isdir(rapidcheck_dir) and os.isdir(rapidcheck_lib_dir) then
        add_includedirs(path.join(rapidcheck_dir, "include"))
        add_linkdirs(rapidcheck_lib_dir)
        add_links("rapidcheck")
        add_defines("RAPIDCHECK_H")
    end
end

-- ---------------------------------------------------------------------------
-- Tests
-- ---------------------------------------------------------------------------
if has_config("tests") then
    target("test_frac")
        set_kind("binary")
        add_deps("Fractions")
        add_files("test/source/*.cpp")
        add_packages("doctest", "fmt", "spdlog")
        add_tests("default")
        add_optional_rapidcheck()
end

-- ---------------------------------------------------------------------------
-- Benchmarks: bench/xmake.lua defines one target per bench/*.cpp
-- ---------------------------------------------------------------------------
if has_config("benchmarks") then
    includes("bench")
end
