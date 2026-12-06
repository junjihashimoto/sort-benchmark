import Lake
open Lake DSL System

package sortlean

-- (d): the unboxed UInt32 array's C functions
target u32array_o pkg : FilePath := do
  let oFile := pkg.buildDir / "c" / "u32array.o"
  let srcJob ← inputTextFile <| pkg.dir / "c" / "u32array.c"
  let weakArgs := #["-I", (← getLeanIncludeDir).toString]
  buildO oFile srcJob weakArgs #["-fPIC", "-O3"] "cc"

extern_lib libu32array pkg := do
  let o ← u32array_o.fetch
  let name := nameToStaticLib "u32array"
  buildStaticLib (pkg.staticLibDir / name) #[o]

lean_exe sortlean where
  root := `Main

lean_exe qslean where
  root := `QsMain
