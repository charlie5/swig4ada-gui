with
     swig4ada_GUI.Compiler,
     swig4ada_GUI.Draft,
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,
     swig4ada_GUI.Module,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Characters.latin_1,
     ada.Directories,
     ada.Environment_Variables,
     ada.Exceptions,
     ada.IO_Exceptions,
     ada.Strings.fixed,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Draft
is
   use
        Ahven,
        swig4ada_GUI.Draft,

        ada.Characters.latin_1,
        ada.Strings.unbounded;


   function full (Name : in String) return String
   is (scratch_Folder & '/' & Name);


   prior_Path : unbounded_String;     -- The PATH ahead of the stand-in for swig4ada which set_Up puts first (platform_Option_Test).


   procedure make (Name : in String;   Text : in String)
   --
   -- Makes a header in the scratch folder.
   --
   is
      use ada.Directories;
   begin
      create_Path (containing_Directory (full (Name)));
      swig4ada_GUI.text_File.save (full (Name), Text & LF);
   end make;



   function own_Standard (is_CPP : in Boolean) return String
   --
   -- The option of the standard which a draft is given where its headers need no other: the
   -- latest which swig4ada knows of those not later than that which the compiler has of itself,
   -- which differs by gcc; "" where that is swig4ada's own.
   --
   is
      Known  : constant swig4ada_GUI.Module.Standards := swig4ada_GUI.Module.Standards_of (is_CPP);
      Result :          Positive                      := Known'First;
   begin
      for Each in Known'Range
      loop
         if Known (Each).Version <= swig4ada_GUI.Compiler.own_Version (is_CPP)
         then
            Result := Each;
         end if;
      end loop;

      return (if Result = Known'First then "" else swig4ada_GUI.Module.Option_of (Known (Result), is_CPP));
   end own_Standard;



   function plain_Options (the_Draft : in Item) return String
   --
   -- The options of the draft, less the own_Standard, as a check of them would else depend on gcc.
   --
   is
      use ada.Strings.fixed;

      Padded : constant String := to_String (the_Draft.Options) & " ";
   begin
      for is_CPP in Boolean
      loop
         declare
            Own   : constant String  := own_Standard (is_CPP);
            First : constant Natural := (if Own = "" then 0 else Index (Padded, Own & " "));
         begin
            if First /= 0
            then
               return trim (Padded (Padded'First .. First - 1) & Padded (First + Own'Length + 1 .. Padded'Last), ada.Strings.Right);
            end if;
         end;
      end loop;

      return trim (Padded, ada.Strings.Right);
   end plain_Options;



   function Lines (the_Draft : in Item) return String
   --
   -- The lines of the draft, less any which are blank or just a comment, each with a '|' after it.
   --
   is
      use ada.Strings.fixed;

      Text   : constant String           := to_String (the_Draft.Text);
      First  :          Positive         := Text'First;
      Last   :          Natural;
      Result :          unbounded_String;
   begin
      while First <= Text'Last
      loop
         Last := Index (Text, [1 => LF], From => First);

         declare
            Line : constant String := Text (First .. Last - 1);
         begin
            if         Line /= ""
              and then (        Index (Line, "//")           /= Line'First
                        or else Index (Line, "// %include """) = Line'First)
            then
               append (Result, Line & '|');
            end if;
         end;

         First := Last + 1;
      end loop;

      return to_String (Result);
   end Lines;



   procedure check (Actual : in String;   Expected : in String)
   is
   begin
      assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
   end check;



   procedure one_Header_Test
   is
      the_Draft : Item;
   begin
      make ("foo.h", "int f (void);");
      the_Draft := to_Draft ([full ("foo.h")]);

      check (to_String (the_Draft.Name),      "foo");
      check (plain_Options (the_Draft),   "-I" & scratch_Folder);
      check (Lines (the_Draft),               "%module foo_c|%{|#include ""foo.h""|%}|%include ""foo.h""|");
   end one_Header_Test;



   procedure Order_Test
   --
   -- The headers are in the order of their use, whatever that of the choice. One with but
   -- simple types is imported, and one which is included on some condition is a comment.
   --
   is
      Expected : constant String :=   "%module foo_c|%{|#include ""foo.h""|#include ""zoo.h""|%}|"
                                    & "%import  ""types.h""     // nothing|%include ""shapes.h""|%include ""foo.h""|%include ""zoo.h""|"
                                    & "// %include ""windows_parts.h""|";
   begin
      make ("types.h",           "typedef int T;");
      make ("windows_parts.h",   "int w;");
      make ("shapes.h",          "#include ""types.h"""  & LF & "struct S { T t; };");
      make ("foo.h",             "#include ""shapes.h""" & LF & "#include ""missing.h""" & LF & "#include <stdio.h>" & LF
                               & "#ifdef _WIN32" & LF & "#include ""windows_parts.h""" & LF & "#endif" & LF & "struct S f (void);");
      make ("zoo.h",             "#include ""foo.h"""    & LF & "#include ""types.h"""   & LF & "T z;");

      check (Lines (to_Draft ([full ("foo.h"), full ("zoo.h")])),   Expected);
      check (Lines (to_Draft ([full ("zoo.h"), full ("foo.h")])),   Expected);
   end Order_Test;



   procedure only_Chosen_Test
   --
   -- Where the functions of the chosen headers alone are asked for, each other header is
   -- imported, though it defines a structure, but those which a chosen header but gathers
   -- together.
   --
   is
      the_Draft : Item;
   begin
      make ("types.h",    "typedef int T;");
      make ("shapes.h",   "#include ""types.h""" & LF & "struct S { T t; };" & LF & "int area (struct S *s);");
      make ("foo.h",      "#include ""shapes.h""" & LF & "struct S f (void);");

      check (Lines (to_Draft ([full ("foo.h")])),     -- As before, the functions of shapes.h go with its structure.
             "%module foo_c|%{|#include ""foo.h""|%}|%import  ""types.h""     // nothing|%include ""shapes.h""|%include ""foo.h""|");

      the_Draft := to_Draft ([full ("foo.h")], only_Chosen => True);
      check (Lines (the_Draft),
             "%module foo_c|%{|#include ""foo.h""|%}|%import  ""types.h""      // nothing|%import  ""shapes.h""     // a function|%include ""foo.h""|");
      assert (ada.Strings.fixed.Index (to_String (the_Draft.Text), "// Each header which was not chosen is imported") /= 0,
              "the draft should tell why ... failed !");

      make ("all.h",      "#include ""shapes.h""" & LF & "#include ""foo.h""");     -- One which but gathers them together.
      check (Lines (to_Draft ([full ("all.h")], only_Chosen => True)),
             "%module all_c|%{|#include ""all.h""|%}|%import  ""types.h""     // nothing|%include ""shapes.h""|%include ""foo.h""|%include ""all.h""|");
   end only_Chosen_Test;



   procedure hidden_Functions_Test
   --
   -- A function which a macro of its name hides is undefined for the wrapper, where the macro
   -- calls it, as HDF5's do, or is nothing, as tcl.h's Tcl_DumpActiveMemory, and for swig4ada
   -- ahead of the header which declares it, where a header ahead defines it, as tcl.h does
   -- those of tclDecls.h, which it includes late.
   --
   is
   begin
      make ("hm/hm.h",         "int hm_a (void);"     & LF & "int hm_b (void);" & LF & "int hm_c (void);" & LF
                             & "#include ""hm_decls.h"""                                                 & LF     -- After most of its declarations.
                             & "#define hm_dump(x)"                                                      & LF
                             & "#define hm_open(...) hm_open (__FILE__, __VA_ARGS__)"                    & LF
                             & "#define hm_stub(x) hm_check (x)");                                                -- One which calls another.
      make ("hm/hm_decls.h",   "int hm_dump (const char *f);"   & LF & "int hm_open (const char *file, int n);" & LF
                             & "int hm_stub (int x);"         & LF & "int hm_check (int x);");
      make ("hm/hm_go.h",      "int hm_go (const char *file, int n);" & LF & "#define hm_go(...) hm_go (__FILE__, __VA_ARGS__)");

      check (Lines (to_Draft ([full ("hm/hm.h"), full ("hm/hm_decls.h")])),
             "%module hm_c|%{|#include ""hm.h""|#undef hm_dump|#undef hm_open|%}|%include ""hm.h""|#undef hm_dump|#undef hm_open|#undef hm_stub|%include ""hm_decls.h""|");
      check (Lines (to_Draft ([full ("hm/hm_go.h")])),     -- Its macro is after it, so only the wrapper sees it.
             "%module hm_go_c|%{|#include ""hm_go.h""|#undef hm_go|%}|%include ""hm_go.h""|");

      make ("hm/hm_go.hpp",    "int hm_go (const char *file, int n);" & LF & "#define hm_go(...) hm_go (__FILE__, __VA_ARGS__)");

      assert (ada.Strings.fixed.Index (to_String (to_Draft ([full ("hm/hm_go.hpp")]).Text), "#undef") = 0,
              "a draft of C++ should not be looked over ... failed !");

      make ("hm/hm_imp.h",     "#include ""hm_go.h""" & LF & "int hm_imp (void);");

      check (Lines (to_Draft ([full ("hm/hm_imp.h")])),     -- Not where the draft but imports it, so does not bind them.
             "%module hm_imp_c|%{|#include ""hm_imp.h""|%}|%import  ""hm_go.h""     // a function|%include ""hm_imp.h""|");

      -- A call of the macro, as LLVM's OMP.inc, a part of the body of a function, has, which
      -- Declaration takes for a declaration.
      --
      make ("hm/hm_err.h",     "#define hm_unreachable(m) hm_fail (m)");
      make ("hm/hm_frag.h",    "#include ""hm_err.h""" & LF & "hm_unreachable (""x"");");

      assert (ada.Strings.fixed.Index (to_String (to_Draft ([full ("hm/hm_frag.h")]).Text), "#undef") = 0,
              "a call of a macro at the start of a declaration should not be taken for a function ... failed !");
   end hidden_Functions_Test;



   procedure late_Macros_Test
   --
   -- A header which another includes after most of its declarations comes after it, but not
   -- where it defines a macro which that one has where only a macro may be, as H5public.h's
   -- 'H5_DLLVAR' of H5api_adpt.h, which swig4ada would else come to undefined, or calls where a
   -- declaration begins, as boost's basic_archive.hpp does serialization/level.hpp's
   -- 'BOOST_CLASS_IMPLEMENTATION (T, E)'.
   --
   is
   begin
      make ("lm/pub.h",    "typedef int a_t;"     & LF & "typedef int b_t;"     & LF & "typedef int c_t;" & LF
                         & "#include ""adpt.h"""  & LF & "#include ""more.h"""  & LF & "API_VAR int v;");
      make ("lm/adpt.h",   "#define API_VAR extern");
      make ("lm/more.h",   "#define MORE 1"       & LF & "int more (void);");     -- Not one which defines but other macros.

      make ("lm/arch.h",   "typedef int a_t;"     & LF & "typedef int b_t;"     & LF & "typedef int c_t;" & LF
                         & "#include ""level.h""" & LF & "#include ""more.h"""  & LF & "IMPL (a_t, 1)");
      make ("lm/level.h",  "#define IMPL(T, E) enum { T##_level = E };");

      check (Lines (to_Draft ([full ("lm/pub.h")])),
             "%module pub_c|%{|#include ""pub.h""|%}|%include ""adpt.h""|%include ""pub.h""|%include ""more.h""|");
      check (Lines (to_Draft ([full ("lm/arch.h")])),
             "%module arch_c|%{|#include ""arch.h""|%}|%include ""level.h""|%include ""arch.h""|%include ""more.h""|");
   end late_Macros_Test;



   procedure computed_Includes_Test
   --
   -- A computed include, as boost/config.hpp's '#include BOOST_PLATFORM_CONFIG', is followed
   -- where each definition of its macro which swig4ada may see names the same header, as of
   -- select_platform_config.hpp's '#elif defined (__linux__)', but not where two may. Within
   -- brackets, the macros which the headers define are expanded alike, as thrust's
   -- '<__THRUST_DEVICE_SYSTEM_ROOT/execution_policy.h>', whose device_system.h defines its
   -- default within an '#ifndef' of itself.
   --
   is
   begin
      make ("ci/lib/select.h",  "#if defined (LIB_OTHER)"             & LF & "#  define LIB_PLATFORM ""lib/other.h""" & LF
                              & "#elif !defined (LIB_NONE)"           & LF & "#  define LIB_PLATFORM ""lib/plain.h""" & LF & "#endif");
      make ("ci/lib/plain.h",   "#define LIB_PLAIN 1"                 & LF & "int plain (void);");
      make ("ci/lib/other.h",   "int other (void);");
      make ("ci/lib/config.h",  "#include ""lib/select.h"""           & LF & "#ifdef LIB_PLATFORM" & LF & "#  include LIB_PLATFORM" & LF & "#endif" & LF
                              & "int f (void);");

      make ("ci/lib/either.h",  "#ifdef LIB_Z"                        & LF & "#  define LIB_X 1"                      & LF & "#endif"   & LF
                              & "#ifdef LIB_X"                        & LF & "#  define LIB_TWO ""lib/plain.h"""      & LF
                              & "#else"                               & LF & "#  define LIB_TWO ""lib/other.h"""      & LF & "#endif");
      make ("ci/lib/two.h",     "#include ""lib/either.h"""           & LF & "#include LIB_TWO"    & LF & "int g (void);");

      make ("ci/lib/sys.h",     "#ifndef LIB_SYS"                     & LF & "#  define LIB_SYS 1"                    & LF & "#endif"   & LF
                              & "#if LIB_SYS == 1"                    & LF & "#  define LIB_SYS_NS cuda"              & LF
                              & "#elif LIB_SYS == 2"                  & LF & "#  define LIB_SYS_NS omp"               & LF & "#endif"   & LF
                              & "#define LIB_SYS_ROOT lib/sys/LIB_SYS_NS");
      make ("ci/lib/pol.h",     "#include ""lib/sys.h"""              & LF & "#define LIB_POL_HEADER <LIB_SYS_ROOT/policy.h>" & LF
                              & "#include LIB_POL_HEADER"             & LF & "#undef LIB_POL_HEADER"                  & LF & "int pol (void);");
      make ("ci/lib/sys/cuda/policy.h", "struct cuda_policy { int x; };");
      make ("ci/lib/sys/omp/policy.h",  "struct omp_policy { int x; };");

      make ("ci/lib/alt.h",     "#ifdef LIB_OMP"                      & LF & "#  define LIB_ALT_NS omp"               & LF
                              & "#else"                               & LF & "#  define LIB_ALT_NS cuda"              & LF & "#endif"   & LF
                              & "#define LIB_ALT_HEADER <lib/sys/LIB_ALT_NS/policy.h>"                                & LF
                              & "#include LIB_ALT_HEADER"             & LF & "int alt (void);");

      check (Lines (to_Draft ([full ("ci/lib/config.h")])),
             "%module config_c|%{|#include ""lib/config.h""|%}|%import  ""lib/select.h""     // a constant"
             & "|%import  ""lib/plain.h""      // a function and a constant|%include ""lib/config.h""|");
      check (Lines (to_Draft ([full ("ci/lib/two.h")])),
             "%module two_c|%{|#include ""lib/two.h""|%}|%import  ""lib/either.h""     // a constant|%include ""lib/two.h""|");
      check (Lines (to_Draft ([full ("ci/lib/pol.h")])),
             "%module pol_c|%{|#include ""lib/pol.h""|%}|%import  ""lib/sys.h""     // a constant"
             & "|%include ""lib/sys/cuda/policy.h""|%include ""lib/pol.h""|");
      check (Lines (to_Draft ([full ("ci/lib/alt.h")])),
             "%module alt_c|%{|#include ""alt.h""|%}|%include ""alt.h""|");
   end computed_Includes_Test;



   procedure Enumerations_Test
   --
   -- An enumeration has no literal but 'nil' when its header is imported, so no value of it
   -- fits a member or a result of its type, and the header is included, as one of a structure
   -- is. One with no name is no type, and its literals are but constants.
   --
   is
   begin
      make ("colours.h",   "enum colour { RED, GREEN };");
      make ("sizes.h",     "typedef enum { SMALL, LARGE } size;");
      make ("flags.h",     "enum { FLAG_A = 1, FLAG_B = 2 };" & LF & "typedef int flags;");
      make ("pen.h",       "#include ""colours.h""" & LF & "#include ""sizes.h""" & LF & "#include ""flags.h""" & LF
                         & "struct pen { enum colour c; size s; flags f; };");

      check (Lines (to_Draft ([full ("pen.h")])),
             "%module pen_c|%{|#include ""pen.h""|%}|"
           & "%include ""colours.h""|%include ""sizes.h""|%import  ""flags.h""     // 2 constants|%include ""pen.h""|");
   end Enumerations_Test;



   procedure mutual_Includes_Test
   is
   begin
      make ("a.h", "#include ""b.h""" & LF & "struct A;");
      make ("b.h", "#include ""a.h""" & LF & "struct B { struct A *a; };");

      check (Lines (to_Draft ([full ("a.h")])),
             "%module a_c|%{|#include ""a.h""|%}|%include ""b.h""|%include ""a.h""|");
   end mutual_Includes_Test;



   procedure undoing_Header_Test
   --
   -- A header which but undefines macros is left out, as upb's port/undef.inc, which undoes the
   -- port/def.inc that each header includes ahead of its declarations, which use its macros:
   -- swig4ada reads a file once, so they would be gone before the first header. One chosen is
   -- kept. Its macros are undefined after the last header which includes one which defines
   -- them, as boost's function_types/detail/pp_loop.hpp includes aliases_def.hpp, which defines
   -- 'member', at its start, and aliases_undef.hpp at its end, and nothing else does.
   --
   is
   begin
      make ("def.inc",     "#define API extern");
      make ("undef.inc",   "#ifdef API" & LF & "#undef API" & LF & "#endif");
      make ("a_api.h",     "#include ""def.inc""" & LF & "API int f (void);" & LF & "#include ""undef.inc""");
      make ("b_api.h",     "#include ""def.inc""" & LF & "API int g (void);" & LF & "#include ""undef.inc""");
      make ("ab_api.h",    "#include ""a_api.h""" & LF & "#include ""b_api.h""");

      make ("aliases_def.hpp",     "#define member BOOST_member_pointer");
      make ("aliases_undef.hpp",   "#undef member");
      make ("loop.hpp",            "#include ""aliases_def.hpp""" & LF & "#include ""aliases_undef.hpp""");
      make ("base.hpp",            "struct base { int member; };");
      make ("top.hpp",             "#include ""loop.hpp""" & LF & "#include ""base.hpp""");

      check (Lines (to_Draft ([full ("ab_api.h")])),
             "%module ab_api_c|%{|#include ""ab_api.h""|%}|"
           & "%import  ""def.inc""     // nothing|%include ""a_api.h""|%include ""b_api.h""|#undef API|%include ""ab_api.h""|");

      check (Lines (to_Draft ([full ("top.hpp")])),
             "%module top_c|%{|#include ""top.hpp""|%}|"
           & "%include ""aliases_def.hpp""|%include ""loop.hpp""|#undef member|"
           & "%include ""base.hpp""|%include ""top.hpp""|");

      check (Lines (to_Draft ([full ("undef.inc")])),
             "%module undef_c|%{|#include ""undef.inc""|%}|%include ""undef.inc""|");

      check (Lines (to_Draft ([full ("ab_api.h"), full ("undef.inc")])),     -- Where the header which includes it first does.
             "%module ab_api_c|%{|#include ""ab_api.h""|%}|"
           & "%import  ""def.inc""     // nothing|%include ""a_api.h""|%include ""undef.inc""|%include ""b_api.h""|%include ""ab_api.h""|");
   end undoing_Header_Test;



   procedure defined_Macro_Test
   --
   -- An include on some condition is followed where it is but whether a macro is defined, and a
   -- header which is followed defines it outside any doubtful part. As fann.h, lib.h has all but
   -- the include of float_lib.h only where LIB_INCLUDE is defined, which float_lib.h does before
   -- it includes lib.h again. That FIXED is defined in a doubtful part does not count. Where
   -- float_lib.h is chosen, it gives lib.h LIB_INCLUDE, which hides the include of fixed_lib.h,
   -- which is then not told of either; nor is lib.h put between a '#define' and an '#undef' of
   -- the macro, as float_lib.h ahead of it defines it for good.
   --
   is
   begin
      make ("float_lib.h",   "#ifndef FLOAT_LIB_H" & LF & "#define FLOAT_LIB_H" & LF & "typedef float T;" & LF
                           & "#define LIB_INCLUDE" & LF & "#include ""lib.h""" & LF & "#endif");
      make ("fixed_lib.h",   "#define FIXED" & LF & "typedef int T;" & LF & "#define LIB_INCLUDE" & LF & "#include ""lib.h""");
      make ("lib.h",         "#ifndef LIB_INCLUDE" & LF
                           &    "#ifdef FIXED" & LF & "#include ""fixed_lib.h""" & LF
                           &    "#else"        & LF & "#include ""float_lib.h""" & LF
                           &    "#endif"       & LF
                           & "#else" & LF
                           &    "#ifdef _WIN32" & LF & "#define FIXED" & LF & "#endif" & LF
                           &    "#include ""lib_data.h""" & LF & "#include ""lib_io.h""" & LF
                           &    "T run (struct D *d);" & LF
                           & "#endif");
      make ("lib_data.h",    "struct D { T t; };");
      make ("lib_io.h",      "int save (struct D *d);");

      check (Lines (to_Draft ([full ("lib.h")])),
             "%module lib_c|%{|#include ""lib.h""|%}|"
           & "%import  ""float_lib.h""     // nothing|%include ""lib_data.h""|%import  ""lib_io.h""        // a function|%include ""lib.h""|"
           & "// %include ""fixed_lib.h""|");

      check (Lines (to_Draft ([full ("float_lib.h")])),
             "%module float_lib_c|%{|#include ""float_lib.h""|%}|"
           & "%include ""float_lib.h""|%include ""lib_data.h""|%import  ""lib_io.h""     // a function|%include ""lib.h""|");

      make ("defines_after.h",   "#include ""uses_m.h""" & LF & "#define M" & LF & "int a (void);");     -- It defines M after it includes that which tests it,
      make ("uses_m.h",          "#ifdef M" & LF & "#include ""m_part.h""" & LF & "#endif" & LF & "int b (void);");
      make ("m_part.h",          "int c (void);");

      check (Lines (to_Draft ([full ("defines_after.h")])),
             "%module defines_after_c|%{|#include ""defines_after.h""|%}|"
           & "%import  ""uses_m.h""     // a function|%include ""defines_after.h""|"
           & "// %include ""m_part.h""|");

      make ("own_after.h",   "int a (void);" & LF & "#ifdef OWN" & LF & "#include ""own_part.h""" & LF & "#endif" & LF & "#define OWN");     -- as does this, of its own, at its end.
      make ("own_part.h",    "int d (void);");

      check (Lines (to_Draft ([full ("own_after.h")])),
             "%module own_after_c|%{|#include ""own_after.h""|%}|"
           & "%include ""own_after.h""|"
           & "// %include ""own_part.h""|");

      make ("build.h",    "#include ""config.h""" & LF                                                     -- Any of several macros will do, as mbedtls's build_info.h
                        & "#if defined (PSA_CONFIG) || \" & LF & "    defined (PSA_C)" & LF                -- includes config_psa.h where its config defines one,
                        & "#include ""psa.h""" & LF & "#endif" & LF
                        & "#if defined (X) || defined (Y)" & LF & "#include ""xy.h""" & LF & "#endif" & LF     -- and not where none is defined.
                        & "int e (void);");
      make ("config.h",   "#define PSA_C");
      make ("psa.h",      "int f (void);");
      make ("xy.h",       "int g (void);");

      check (Lines (to_Draft ([full ("build.h")])),
             "%module build_c|%{|#include ""build.h""|%}|"
           & "%import  ""config.h""     // nothing|%import  ""psa.h""        // a function|%include ""build.h""|"
           & "// %include ""xy.h""|");

      make ("drbg.h",       "#include ""conf.h""" & LF                                                        -- A macro which a header defines only where another is
                          & "#if !defined (AES_C)" & LF & "#define USE_PSA" & LF & "#endif" & LF              -- not defined, as mbedtls's ctr_drbg.h does, is not
                          & "#if defined (USE_PSA)" & LF & "#include ""psa_api.h""" & LF                     -- defined where a header ahead defines that,
                          & "#else" & LF & "#include ""aes.h""" & LF & "#endif" & LF
                          & "int r (void);");
      make ("conf.h",       "#define AES_C");
      make ("psa_api.h",    "int p (void);");
      make ("aes.h",        "int a (void);");

      check (Lines (to_Draft ([full ("drbg.h")])),
             "%module drbg_c|%{|#include ""drbg.h""|%}|"
           & "%import  ""conf.h""     // nothing|%import  ""aes.h""      // a function|%include ""drbg.h""|");

      make ("top.h",        "#include ""has_m.h""" & LF                                                       -- nor is an include which such a macro hides,
                          & "#ifndef HAVE_M" & LF & "#include ""fallback.h""" & LF & "#endif" & LF
                          & "int t (void);");
      make ("has_m.h",      "#ifndef HAS_M_H" & LF & "#define HAS_M_H" & LF & "#define HAVE_M" & LF & "int m (void);" & LF & "#endif");     -- Not hidden by its guard.
      make ("fallback.h",   "int f (void);");

      check (Lines (to_Draft ([full ("top.h")])),
             "%module top_c|%{|#include ""top.h""|%}|"
           & "%import  ""has_m.h""     // a function|%include ""top.h""|");

      make ("user.h",       "#include ""no_feature.h""" & LF & "#include ""mid.h""" & LF                     -- and a macro which another header defines so does not
                          & "#if defined (FEATURE)" & LF & "#include ""feature.h""" & LF & "#endif" & LF     -- make an include likely.
                          & "int u (void);");
      make ("no_feature.h", "#define NO_FEATURE");
      make ("mid.h",        "#ifndef NO_FEATURE" & LF & "#define FEATURE" & LF & "#endif" & LF & "int m2 (void);");
      make ("feature.h",    "int g2 (void);");

      check (Lines (to_Draft ([full ("user.h")])),
             "%module user_c|%{|#include ""user.h""|%}|"
           & "%import  ""no_feature.h""     // nothing|%import  ""mid.h""            // a function|%include ""user.h""|"
           & "// %include ""feature.h""|");

      make ("lambda.h",     "#include ""lambda_cfg.h""" & LF                                                  -- Only a plain definition hides an include: boost's
                          & "#if !defined (NO_FULL)" & LF & "#include ""full.h""" & LF & "#endif" & LF       -- config/lambda.hpp defines its macro within more.
                          & "int l (void);");
      make ("lambda_cfg.h", "#if !defined (NO_FULL) && defined (OLD_COMPILER)" & LF & "#define NO_FULL" & LF & "#endif");
      make ("full.h",       "int f3 (void);");

      check (Lines (to_Draft ([full ("lambda.h")])),
             "%module lambda_c|%{|#include ""lambda.h""|%}|"
           & "%import  ""lambda_cfg.h""     // nothing|%import  ""full.h""           // a function|%include ""lambda.h""|");

      make ("user2.h",      "#include ""no_feature2.h""" & LF & "#include ""mid2.h""" & LF                   -- Nor does it hide a macro.
                          & "#if defined (FEATURE2)" & LF & "#include ""feature2.h""" & LF & "#endif" & LF
                          & "int u2 (void);");
      make ("no_feature2.h", "#if !defined (NO_FEATURE2) && defined (OLD_COMPILER)" & LF & "#define NO_FEATURE2" & LF & "#endif");
      make ("mid2.h",       "#ifndef NO_FEATURE2" & LF & "#define FEATURE2" & LF & "#endif" & LF & "int m3 (void);");
      make ("feature2.h",   "int g3 (void);");

      check (Lines (to_Draft ([full ("user2.h")])),
             "%module user2_c|%{|#include ""user2.h""|%}|"
           & "%import  ""no_feature2.h""     // nothing|%import  ""mid2.h""            // a function|%import  ""feature2.h""        // a function|"
           & "%include ""user2.h""|");
   end defined_Macro_Test;



   procedure value_Include_Test
   --
   -- An include on the value of a macro is followed where swig4ada is sure to take its condition
   -- for true, by the values which the headers that have been ordered define surely, with the
   -- macros which those name: boost's auto_rec.hpp includes limits/auto_rec_256.hpp within '#if
   -- BOOST_PP_LIMIT_MAG == 256', which its config/limits.hpp defines as 256. Not one whose
   -- condition is false, nor one on a macro which no header defines, as it may be defined ahead.
   --
   is
   begin
      make ("rec.h",         "#include ""pp_limits.h"""                            & LF
                           & "#if MAG == 256"    & LF & "#include ""rec_256.h"""   & LF
                           & "#elif MAG == 512"  & LF & "#include ""rec_512.h"""   & LF
                           & "#endif"                                              & LF
                           & "#if WHILE == 256"  & LF & "#include ""while_256.h""" & LF     -- As its body names MAG.
                           & "#endif"                                              & LF
                           & "#if OTHER == 1"    & LF & "#include ""other.h"""     & LF
                           & "#endif"                                              & LF
                           & "int r (void);");
      make ("pp_limits.h",   "#define MAG 256" & LF & "#define WHILE MAG");
      make ("rec_256.h",     "int r256 (void);");
      make ("rec_512.h",     "int r512 (void);");
      make ("while_256.h",   "int w256 (void);");
      make ("other.h",       "int o (void);");

      check (Lines (to_Draft ([full ("rec.h")])),
             "%module rec_c|%{|#include ""rec.h""|%}|"
           & "%import  ""pp_limits.h""     // 2 constants|%import  ""rec_256.h""       // a function|%import  ""while_256.h""     // a function|"
           & "%include ""rec.h""|"
           & "// %include ""rec_512.h""|// %include ""other.h""|");
   end value_Include_Test;



   procedure seen_Include_Test
   --
   -- An include whose condition names a macro which a header ordered ahead defines, but in a
   -- part which is not sure, is followed where swig4ada is sure to take the condition for true
   -- as it reads the headers ordered, with the macros which it is to be given, and one which
   -- nothing defines is not defined: boost's cstdfloat_cmath.hpp includes nothrow.hpp within
   -- '#if defined(BOOST_CSTDFLOAT_HAS_INTERNAL_FLOAT128_T) && defined(BOOST_MATH_USE_FLOAT128)
   -- && !defined(BOOST_CSTDFLOAT_NO_LIBQUADMATH_SUPPORT)', whose first two its headers define
   -- each by the one before, the first where swig4ada's _GLIBCXX_USE_FLOAT128 is defined. Not
   -- where the condition does not hold, nor where swig4ada knows not '-compiler-macros', as a
   -- name which nothing defines may then be defined. Nor is an include on whether a macro is
   -- defined followed where a header ordered defines it in a part which to_Header is sure of,
   -- and swig4ada does not see: boost's libstdcpp3.hpp defines BOOST_NO_CXX11_HDR_FUNCTIONAL
   -- within '#if (BOOST_LIBSTDCXX_VERSION < 40300) || ...', which holds where no macro is
   -- defined, and not where __GNUC__ is, by which it defines its version, and boost parameter's
   -- tagged_argument.hpp includes boost/function.hpp on it. An include which is doubtful but
   -- for whether a macro is defined is weighed so too: grpc's port_platform.h defines
   -- GPR_GCC_ATOMIC for Linux, and undefines it within '#if defined(GPR_GCC_ATOMIC) &&
   -- !defined(__ATOMIC_RELAXED)', which swig4ada defines, and atm.h includes atm_gcc_atomic.h
   -- within '#if defined(GPR_GCC_ATOMIC)'. Scripts stand in for swig4ada.
   --
   is
      use ada.Strings.fixed;

      function Draft_of (Folder : in String;   Knows : in Boolean;
                                               Name  : in String := "sn/cmath.h") return String
      is
      begin
         make (Folder & "/swig4ada", "#!/bin/sh"                                                                            & LF
                                   & (if Knows then "" else "case "" $* "" in *"" -compiler-macros ""*) exit 1;; esac" & LF)     -- As one which knows it not.
                                   & "for Each; do Probe=$Each; done"                                                       & LF
                                   & "sed -e 's/@ __GNUC__$/@ 1/' ""$Probe""");
         GNAT.OS_Lib.set_Executable (full (Folder & "/swig4ada"));
         ada.Environment_Variables.set ("PATH", full (Folder) & ":" & to_String (prior_Path));

         return Text : constant String := to_String (to_Draft ([full (Name)]).Text)
         do
            ada.Environment_Variables.set ("PATH", to_String (prior_Path));
         end return;
      end Draft_of;

   begin
      make ("sn/gcc.h",     "#if defined (__GNUC__) && !defined (__STRICT_ANSI__)"                 & LF & "#define HAS_F128"     & LF
                          & "#endif"                                                              & LF
                          & "int g (void);");
      make ("sn/types.h",   "#if defined (HAS_F128)"                                              & LF & "#define USE_F128"     & LF
                          & "#endif"                                                              & LF
                          & "#if defined (USE_F128)"                                              & LF & "#define NATIVE 1"     & LF
                          & "#else"                                                               & LF & "#define NATIVE 0"     & LF
                          & "#endif"                                                              & LF
                          & "#if NATIVE == 1"                                                     & LF & "#define HAS_INTERNAL" & LF
                          & "#endif"                                                              & LF
                          & "int t (void);");
      make ("sn/cmath.h",   "#include ""gcc.h"""                                                  & LF
                          & "#include ""types.h"""                                                & LF
                          & "#if defined (HAS_INTERNAL) && defined (USE_F128) && !defined (NO_QUAD)" & LF & "#include ""nothrow.h""" & LF
                          & "#endif"                                                              & LF
                          & "#if defined (HAS_INTERNAL) && defined (NOWHERE)"                     & LF & "#include ""never.h"""   & LF
                          & "#endif"                                                              & LF
                          & "int c (void);");
      make ("sn/nothrow.h", "int n (void);");
      make ("sn/never.h",   "int v (void);");
      make ("sn/stdlib.h",  "#define LIB_VERSION (__GNUC__ * 10000)"                              & LF
                          & "#if LIB_VERSION < 5000"                                              & LF & "#define NO_FUNC"      & LF
                          & "#endif"                                                              & LF
                          & "int l (void);");
      make ("sn/param.h",   "#include ""stdlib.h"""                                               & LF
                          & "#if defined (NO_FUNC)"                                               & LF & "#include ""function.h""" & LF
                          & "#endif"                                                              & LF
                          & "int p (void);");
      make ("sn/function.h", "int f (void);");
      make ("sn/port.h",     "#if defined (__GNUC__)"                                              & LF & "#define GCC_ATOMIC 1" & LF
                          & "#endif"                                                              & LF
                          & "#if defined (GCC_ATOMIC) && !defined (__GNUC__)"                     & LF & "#undef GCC_ATOMIC"    & LF & "#define GCC_SYNC 1" & LF
                          & "#endif"                                                              & LF
                          & "int o (void);");
      make ("sn/atm.h",      "#include ""port.h"""                                                 & LF
                          & "#if defined (GCC_ATOMIC)"                                            & LF & "#include ""atm_a.h""" & LF
                          & "#elif defined (GCC_SYNC)"                                            & LF & "#include ""atm_s.h""" & LF
                          & "#endif"                                                              & LF
                          & "int m (void);");
      make ("sn/atm_a.h",    "int a (void);");
      make ("sn/atm_s.h",    "int s (void);");

      declare
         Text : constant String := Draft_of ("sn_bin", Knows => True);
      begin
         assert (Index (Text, """nothrow.h""") /= 0 and then Index (Text, "// %include ""nothrow.h""") = 0,   "the include which swig4ada is sure to see should be followed ... failed !" & LF & Text);
         assert (Index (Text, "// %include ""never.h""") /= 0,                                                 "but not one which it does not see ... failed !"                 & LF & Text);
      end;

      declare
         Text : constant String := Draft_of ("sn_old", Knows => False);
      begin
         assert (Index (Text, "// %include ""nothrow.h""") /= 0,   "nor any where swig4ada knows not '-compiler-macros' ... failed !" & LF & Text);
      end;

      declare
         Text : constant String := Draft_of ("sn_bin", Knows => True, Name => "sn/param.h");
      begin
         assert (Index (Text, "// %include ""function.h""") /= 0,   "an include on a macro which swig4ada does not see defined should not be followed ... failed !" & LF & Text);
      end;

      declare
         Text : constant String := Draft_of ("sn_old", Knows => False, Name => "sn/param.h");
      begin
         assert (         Index (Text, """function.h""") /= 0
                 and then Index (Text, "// %include ""function.h""") = 0,   "but it should be where swig4ada knows not '-compiler-macros' ... failed !" & LF & Text);
      end;

      declare
         Text : constant String := Draft_of ("sn_bin", Knows => True, Name => "sn/atm.h");
      begin
         assert (         Index (Text, """atm_a.h""") /= 0
                 and then Index (Text, "// %include ""atm_a.h""") = 0,   "an include on whether a macro is defined which swig4ada sees should be followed ... failed !" & LF & Text);
         assert (Index (Text, "// %include ""atm_s.h""") /= 0,           "but not the part after it ... failed !"                                                         & LF & Text);
      end;

      declare
         Text : constant String := Draft_of ("sn_old", Knows => False, Name => "sn/atm.h");
      begin
         assert (Index (Text, "// %include ""atm_a.h""") /= 0,   "nor where swig4ada knows not '-compiler-macros' ... failed !" & LF & Text);
      end;
   end seen_Include_Test;



   procedure language_Include_Test
   --
   -- An include within a part for C++ alone is followed in a draft of C++, as g++ reads it, as
   -- Qt's qglobal.h includes qflags.h and the like within '#if defined(__cplusplus)', which the
   -- draft did not follow, so that it defined Qt's macros of them as gcc does; and it is but a
   -- comment in a draft of C, as zbar.h includes its classes so.
   --
   is
   begin
      make ("lg/top.hpp",   "#include ""glob.h"""                            & LF
                          & "class Top { public: int t (); };");
      make ("lg/glob.h",    "#if defined(__cplusplus)"                       & LF & "#include ""flags.hpp""" & LF
                          & "#endif"                                         & LF
                          & "int g (void);");
      make ("lg/flags.hpp", "class Flags { public: int f (); };");
      make ("lg/c.h",       "#ifdef __cplusplus"                             & LF & "#include ""cls.hpp"""   & LF
                          & "#endif"                                         & LF
                          & "int c (void);");
      make ("lg/cls.hpp",   "class Cls { public: int k (); };");

      check (Lines (to_Draft ([full ("lg/top.hpp")])),
             "%module top_c|%{|#include ""top.hpp""|%}|"
           & "%include ""flags.hpp""|%import  ""glob.h""     // a function|"
           & "%include ""top.hpp""|");

      check (Lines (to_Draft ([full ("lg/c.h")])),
             "%module c_c|%{|#include ""c.h""|%}|"
           & "%include ""c.h""|"
           & "// %include ""cls.hpp""|");
   end language_Include_Test;



   procedure prior_Include_Test
   --
   -- An include within a part after others of its '#if', which is taken for one that swig4ada
   -- sees, is not followed where a header ordered ahead makes their condition sure, as boost
   -- parser's tuple.hpp includes boost/hana.hpp in the '#else' of '#if BOOST_PARSER_USE_STD_TUPLE',
   -- which its config.hpp defines as 1, and g++ does not read hana there; but not by a macro
   -- which is defined within a part that is taken for one which swig4ada sees for a '!' ahead
   -- of more, as asio's detail/config.hpp defines BOOST_ASIO_HAS_IO_URING_AS_DEFAULT, on whose
   -- '#else' its impl/scheduler.ipp includes reactor.hpp, which g++ reads.
   --
   is
   begin
      make ("pc/tuple.h",  "#include ""config.h"""                          & LF
                         & "#if STD_TUPLE"                                  & LF & "int t (void);"           & LF
                         & "#else"                                          & LF & "#include ""hana.h"""     & LF
                         & "#endif");
      make ("pc/config.h", "#if defined (USE_HANA)"                         & LF & "#define STD_TUPLE 0"     & LF
                         & "#else"                                          & LF & "#define STD_TUPLE 1"     & LF
                         & "#endif"                                         & LF
                         & "int c (void);");
      make ("pc/hana.h",   "int h (void);");
      make ("pc/other.h",  "#if STD_TUPLE"                                  & LF & "int o (void);"           & LF     -- Not where nothing
                         & "#else"                                          & LF & "#include ""hana.h"""     & LF     -- defines it.
                         & "#endif");
      make ("pc/sched.h",  "#include ""asio.h"""                            & LF
                         & "#if defined (URING_DEFAULT)"                    & LF & "int u (void);"           & LF
                         & "#else"                                          & LF & "#include ""reactor.h"""  & LF
                         & "#endif"                                         & LF
                         & "int s (void);");
      make ("pc/asio.h",   "#if !defined (EPOLL) && defined (URING)"        & LF & "#define URING_DEFAULT 1" & LF
                         & "#endif"                                         & LF
                         & "int a (void);");
      make ("pc/reactor.h", "int r (void);");

      check (Lines (to_Draft ([full ("pc/tuple.h")])),
             "%module tuple_c|%{|#include ""tuple.h""|%}|"
           & "%import  ""config.h""     // a function and a constant|"
           & "%include ""tuple.h""|");

      check (Lines (to_Draft ([full ("pc/other.h")])),
             "%module other_c|%{|#include ""other.h""|%}|"
           & "%include ""other.h""|"
           & "%include ""hana.h""|");     -- After it, as most of its declarations come first.

      check (Lines (to_Draft ([full ("pc/sched.h")])),
             "%module sched_c|%{|#include ""sched.h""|%}|"
           & "%import  ""asio.h""        // a function|"
           & "%import  ""reactor.h""     // a function|"
           & "%include ""sched.h""|");
   end prior_Include_Test;



   procedure bare_Include_Test
   --
   -- A part of an '#if', or of an '#elif' after parts which may not be seen, which swig4ada sees
   -- where no macro is defined but its own is taken for that which it sees, and its '#else' for
   -- one which it may not, as of an '#if' whose condition begins with a '!': boost's
   -- type_index.hpp includes stl_type_index.hpp within '#elif (!defined (BOOST_NO_RTTI) && ...)
   -- || defined (BOOST_MSVC)', and else ctti_type_index.hpp, which the draft followed, and g++
   -- does not read, so that the wrapper did not compile.
   --
   is
   begin
      make ("bare/ti.h",     "#if defined (USER)"                                               & LF & "#include ""user.h""" & LF
                           & "#elif (!defined (NO_RTTI) && !defined (FORCE)) || defined (MSVC)" & LF & "#include ""stl.h"""  & LF
                           & "#else"                                                            & LF & "#include ""ctti.h""" & LF
                           & "#endif"                                                           & LF
                           & "#if 1"                                                            & LF & "#include ""one.h"""  & LF
                           & "#else"                                                            & LF & "#include ""none.h""" & LF
                           & "#endif"                                                           & LF
                           & "#if defined (SWIG) || defined (OTHER)"                            & LF & "#include ""sw.h"""   & LF
                           & "#else"                                                            & LF & "#include ""nsw.h"""  & LF
                           & "#endif"                                                           & LF
                           & "#if VERSION > 2"                                                  & LF & "#include ""new.h"""  & LF     -- Not one which it does not see,
                           & "#else"                                                            & LF & "#include ""old.h"""  & LF     -- whose '#else' it does,
                           & "#endif"                                                           & LF
                           & "#if SIZE <= 10"                                                   & LF & "#include ""c10.h"""  & LF     -- nor one after a part which it
                           & "#elif SIZE <= 20"                                                 & LF & "#include ""c20.h"""  & LF     -- sees, as boost fusion's
                           & "#elif SIZE <= 30"                                                 & LF & "#include ""c30.h"""  & LF     -- vector_chooser.hpp.
                           & "#else"                                                            & LF & "#include ""c40.h"""  & LF
                           & "#endif"                                                           & LF
                           & "int ti (void);");

      for Each of swig4ada_GUI.Filenames.Vector' (["user", "stl", "ctti", "one", "none", "sw", "nsw", "new", "old", "c10", "c20", "c30", "c40"])
      loop
         make ("bare/" & Each & ".h", "int " & Each & "_f (void);");
      end loop;

      check (Lines (to_Draft ([full ("bare/ti.h")])),
             "%module ti_c|%{|#include ""ti.h""|%}|"
           & "%import  ""stl.h""     // a function|%import  ""one.h""     // a function|%import  ""sw.h""      // a function|"
           & "%import  ""old.h""     // a function|%import  ""c10.h""     // a function|"
           & "%include ""ti.h""|"
           & "// %include ""user.h""|// %include ""ctti.h""|// %include ""none.h""|// %include ""nsw.h""|// %include ""new.h""|"
           & "// %include ""c20.h""|// %include ""c30.h""|// %include ""c40.h""|");
   end bare_Include_Test;



   procedure scoped_Include_Test
   --
   -- A header which another includes within the braces of a namespace declares what is of it,
   -- so its line is within the namespace too: clang's Attr.h includes Attrs.inc, which declares
   -- the classes of its attributes, within 'namespace clang {', and ASTFwd.h TypeNodes.inc, of
   -- 'class BuiltinType;' and the like, by X-macros, so that swig4ada took them for classes of
   -- the global namespace, and the wrapper named them so. Not within one which has no name, as
   -- the interface file can not open it, nor one whose name has more than names and '::', as an
   -- attribute or a macro of one.
   --
   is
   begin
      make ("scoped/fwd.h",     "namespace k {"                              & LF
                              & "#define NODE(Name) class Name##Type;"      & LF & "#include ""nodes.inc""" & LF & "#undef NODE" & LF
                              & "namespace diag {"                           & LF & "#include ""diags.inc""" & LF & "}" & LF
                              & "}");
      make ("scoped/nodes.inc", "NODE(Builtin)"                              & LF & "NODE(Pointer)");
      make ("scoped/diags.inc", "enum Diag { first, last };");
      make ("scoped/attrs.inc", "class LoopAttr { public: static LoopAttr * create (Context & c); };");
      make ("scoped/hide.inc",  "int hide_f (void);");
      make ("scoped/main.h",    "#include ""fwd.h"""                         & LF
                              & "namespace k {"                              & LF & "class Context { public: int n; };" & LF
                              & "#include ""attrs.inc"""                     & LF
                              & "}"                                          & LF
                              & "namespace {"                                & LF & "#include ""hide.inc""" & LF & "}" & LF
                              & "namespace [[deprecated]] old {"             & LF & "#include ""old.inc"""  & LF & "}" & LF
                              & "namespace k VISIBLE (default) {"            & LF & "#include ""vis.inc"""  & LF & "}" & LF
                              & "class Type { public: const k::BuiltinType * builtin () const; };");
      make ("scoped/old.inc",   "int old_f (void);");
      make ("scoped/vis.inc",   "int vis_f (void);");

      check (Lines (to_Draft ([full ("scoped/main.h")])),
             "%module main_c|%{|#include ""main.h""|%}|%import  ""fwd.h""         // nothing|"
           & "#define NODE(Name) class Name##Type;|"
           & "namespace k {     // As the header which includes it does.|%import  ""nodes.inc""     // nothing|}|"
           & "#undef NODE|"
           & "namespace k { namespace diag {     // As the header which includes it does.|%include ""diags.inc""|} }|"
           & "namespace k {     // As the header which includes it does.|%include ""attrs.inc""|}|"
           & "%import  ""hide.inc""      // a function|%import  ""old.inc""       // a function|%import  ""vis.inc""       // a function|"
           & "%include ""main.h""|");
   end scoped_Include_Test;



   procedure given_Macros_Test
   --
   -- A header which another includes with a macro defined, which it tests, is put between a
   -- '#define' and an '#undef' of it, as a compiler reads it with the macro, and its includes
   -- are followed as the macro has them. As libxml2's tree.h, tree.h has all but its include of
   -- parser.h only where INTERNALS is defined, which parser.h, and valid.h, define around their
   -- include of it. So it is ordered where parser.h includes it, ahead of its declarations.
   --
   is
      the_Draft : Item;
   begin
      make ("given/tree.h",      "#ifndef INTERNALS"   & LF & "#include ""parser.h"""   & LF
                               & "#else"               & LF & "#ifndef TREE_H"          & LF & "#define TREE_H" & LF
                               &                              "#include ""chars.h"""    & LF
                               &                              "struct Node { xchar c; };" & LF & "int tree_f (struct Node *n);" & LF
                               &                              "#endif"                  & LF
                               & "#endif");
      make ("given/chars.h",     "typedef char xchar;");
      make ("given/parser.h",    "#ifndef PARSER_H"    & LF & "#define PARSER_H"        & LF
                               & "#define INTERNALS"   & LF & "#include ""tree.h"""     & LF & "#undef INTERNALS" & LF
                               & "#include ""valid.h""" & LF
                               & "struct Parser { struct Node *root; };" & LF
                               & "#endif");
      make ("given/valid.h",     "#define INTERNALS"   & LF & "#include ""tree.h"""     & LF & "#undef INTERNALS" & LF
                               & "struct Valid { struct Node *n; };");

      the_Draft := to_Draft ([full ("given/tree.h")]);

      check (Lines (the_Draft),   "%module tree_c|%{|#include ""tree.h""|%}|"
                                & "%import  ""chars.h""     // nothing|"
                                & "#define INTERNALS|%include ""tree.h""|#undef INTERNALS|"
                                & "%include ""valid.h""|%include ""parser.h""|");
      assert (Index (the_Draft.Text, "#define and an #undef of the macro") /= 0,
              "the draft should tell of its '#define's ... failed !");

      -- As python's listobject.h, list.h defines one just ahead of an include of a header which
      -- is an error without it, with a value, and undefines it after.
      --
      make ("given/list.h",      "#ifndef LIST_H"      & LF & "#define LIST_H"          & LF
                               & "#ifndef LIMITED"     & LF & "#  define CPY_LIST_H 1"  & LF & "#  include ""cpy_list.h""" & LF & "#  undef CPY_LIST_H" & LF
                               & "#endif"              & LF
                               & "int list_len (void);" & LF
                               & "#endif");
      make ("given/cpy_list.h",  "#ifndef CPY_LIST_H"  & LF & "#  error ""include list.h""" & LF & "#endif" & LF
                               & "#ifdef CPY_LIST_H"   & LF & "int cpy_len (void);"     & LF & "#endif");

      the_Draft := to_Draft ([full ("given/list.h")]);

      check (Lines (the_Draft),   "%module list_c|%{|#include ""list.h""|%}|"
                                & "%define CPY_LIST_H 1 %enddef|%import  ""cpy_list.h""     // a function|#undef CPY_LIST_H|"     -- Not as a constant of the module.
                                & "%include ""list.h""|");

      make ("given/lz.h",        "int lz (void);"        & LF                                                                    -- Those which follow each other
                               & "#define LZ_INTERNAL 1" & LF & "#include ""lz_one.h""" & LF & "#include ""lz_two.h""" & LF     -- with the same are put together,
                               & "#undef LZ_INTERNAL");                                                                          -- as are lzma's, at its end.
      make ("given/lz_one.h",    "#ifndef LZ_INTERNAL" & LF & "#error ""include lz.h""" & LF & "#endif" & LF & "int one (void);");
      make ("given/lz_two.h",    "#ifndef LZ_INTERNAL" & LF & "#error ""include lz.h""" & LF & "#endif" & LF & "int two (void);");

      check (Lines (to_Draft ([full ("given/lz.h")])),
             "%module lz_c|%{|#include ""lz.h""|%}|%include ""lz.h""|%define LZ_INTERNAL 1 %enddef|%include ""lz_one.h""|%include ""lz_two.h""|"
           & "#undef LZ_INTERNAL|");

      make ("given/self.h",      "#ifdef SELF_CYCLE"     & LF & "#include ""self_other.h""" & LF & "#endif" & LF     -- One which includes itself,
                               & "#ifndef SELF_H"        & LF & "#define SELF_H"         & LF                        -- as fltk's FL/math.h does,
                               & "#define SELF_CYCLE"    & LF & "#include ""self.h"""    & LF & "#undef SELF_CYCLE" & LF
                               & "int self (void);"      & LF & "#endif");                                           -- is not given its own guard.
      make ("given/self_other.h", "int other (void);");

      check (Lines (to_Draft ([full ("given/self.h")])),
             "%module self_c|%{|#include ""self.h""|%}|%include ""self.h""|// %include ""self_other.h""|");

      make ("given/wmain.h",     "#define WRAP" & LF & "#include ""w.h""" & LF & "#undef WRAP" & LF & "#include ""wlater.h""" & LF
                               & "int m (void);");
      make ("given/w.h",         "#ifdef WRAP" & LF & "int w (void);"  & LF & "#endif");
      make ("given/wlater.h",    "#ifdef WRAP" & LF & "int wl (void);" & LF & "#endif");     -- One after them is told what it binds

      check (Lines (to_Draft ([full ("given/wmain.h")])),                                -- without the macro.
             "%module wmain_c|%{|#include ""wmain.h""|%}|#define WRAP|%import  ""w.h""          // a function|#undef WRAP|"
           & "%import  ""wlater.h""     // nothing|%include ""wmain.h""|");

      make ("given/keeps.h",     "#define KEPT" & LF & "#include ""kept.h""" & LF & "int k (void);");     -- One which the header which includes it keeps,
      make ("given/kept.h",      "#ifdef KEPT" & LF & "int kept (void);" & LF & "#endif");

      check (Lines (to_Draft ([full ("given/keeps.h")])),
             "%module keeps_c|%{|#include ""keeps.h""|%}|#define KEPT|%import  ""kept.h""     // a function|#undef KEPT|%include ""keeps.h""|");

      make ("given/twice.h",     "#include ""once.h""" & LF & "#define NEED" & LF & "#include ""once.h""" & LF & "int t (void);");
      make ("given/once.h",      "#ifndef ONCE_H"      & LF & "#define ONCE_H"         & LF     -- but not one which the header has been read without.
                               & "#ifdef NEED"         & LF & "#include ""extra.h"""   & LF & "#endif" & LF
                               & "int o (void);"       & LF
                               & "#endif");
      make ("given/extra.h",     "int e (void);");

      check (Lines (to_Draft ([full ("given/twice.h")])),
             "%module twice_c|%{|#include ""twice.h""|%}|%import  ""once.h""     // a function|%include ""twice.h""|// %include ""extra.h""|");

      make ("given/qg.h",        "#define QG_H" & LF & "#include ""qsys.h""" & LF & "int qg (void);");     -- Not one which but guards an include, as Qt's,
      make ("given/qsys.h",      "#ifndef QG_H" & LF & "#include ""qg.h""" & LF & "#endif" & LF & "int qsys (void);");

      check (Lines (to_Draft ([full ("given/qg.h")])),
             "%module qg_c|%{|#include ""qg.h""|%}|%import  ""qsys.h""     // a function|%include ""qg.h""|");

      make ("given/opts.h",      "#define OPT(Name) int get_##Name (void);" & LF & "#include ""opts.def""" & LF     -- A macro of parameters is given,
                               & "#undef OPT"              & LF & "int opts (void);");
      make ("given/opts.def",    "#ifndef OPT"             & LF & "#error ""define OPT"""   & LF & "#endif"      & LF
                               & "OPT (width)"             & LF & "OPT (height)");

      check (Lines (to_Draft ([full ("given/opts.h")])),     -- as an X-macro, which declares what a compiler sees there,
             "%module opts_c|%{|#include ""opts.h""|%}|#define OPT(Name) int get_##Name (void);|%import  ""opts.def""     // nothing|"
           & "#undef OPT|%include ""opts.h""|");

      make ("given/ver.h",       "#define VER_CHECK(v) (v)" & LF & "#include ""feat.h""" & LF & "int ver (void);");     -- or one which is but tested.
      make ("given/feat.h",      "#if VER_CHECK (1)"      & LF & "int feat (void);"    & LF & "#endif");

      check (Lines (to_Draft ([full ("given/ver.h")])),
             "%module ver_c|%{|#include ""ver.h""|%}|#define VER_CHECK(v) (v)|%import  ""feat.h""     // a function|#undef VER_CHECK|%include ""ver.h""|");

      make ("given/ping.h",      "#define PING" & LF & "#include ""pong.h""" & LF & "#ifdef PONG" & LF & "struct Ping { int i; };" & LF & "#endif");
      make ("given/pong.h",      "#define PONG" & LF & "#include ""ping.h""" & LF & "#ifdef PING" & LF & "struct Pong { int o; };" & LF & "#endif");

      check (Lines (to_Draft ([full ("given/ping.h")])),     -- Each is visited again but once, so the draft ends, though a compiler would not.
             "%module ping_c|%{|#include ""ping.h""|%}|#define PING|%include ""pong.h""|#undef PING|%include ""ping.h""|");

      make ("given/core.h",      "#ifndef CORE_MODULE_H" & LF & "#define CORE_MODULE_H" & LF     -- One which a header further up has defined,
                               & "#include ""array.h"""  & LF & "int core (void);"     & LF     -- as Eigen/Core its guard, ahead of Array.h,
                               & "#endif");
      make ("given/array.h",     "#include ""check.h"""  & LF & "int array (void);");           -- which includes its InternalHeaderCheck.h,
      make ("given/check.h",     "#ifndef CORE_MODULE_H" & LF & "#error ""include core.h""" & LF & "#endif");

      check (Lines (to_Draft ([full ("given/core.h")])),
             "%module core_c|%{|#include ""core.h""|%}|#define CORE_MODULE_H|%import  ""check.h""     // nothing|#undef CORE_MODULE_H|"
           & "%import  ""array.h""     // a function|%include ""core.h""|");

      make ("given/outer.h",     "#define OUTER"         & LF & "#include ""mid.h"""   & LF & "int outer (void);");     -- and so hides an include.
      make ("given/mid.h",       "#include ""deep.h"""   & LF & "int mid (void);");
      make ("given/deep.h",      "#ifndef OUTER"         & LF & "#include ""alone.h""" & LF & "#endif" & LF & "int deep (void);");
      make ("given/alone.h",     "int alone (void);");

      check (Lines (to_Draft ([full ("given/outer.h")])),
             "%module outer_c|%{|#include ""outer.h""|%}|%import  ""deep.h""     // a function|%import  ""mid.h""      // a function|%include ""outer.h""|");

      make ("given/late.h",      "#include ""mid_l.h"""  & LF & "#define LATE"           & LF & "int late (void);");     -- Not one which it defines after.
      make ("given/mid_l.h",     "#include ""deep_l.h""" & LF & "int mid_l (void);");
      make ("given/deep_l.h",    "#ifndef LATE"          & LF & "#include ""alone_l.h""" & LF & "#endif" & LF & "int deep_l (void);");
      make ("given/alone_l.h",   "int alone_l (void);");

      check (Lines (to_Draft ([full ("given/late.h")])),
             "%module late_c|%{|#include ""late.h""|%}|%import  ""alone_l.h""     // a function|%import  ""deep_l.h""      // a function|"
           & "%import  ""mid_l.h""       // a function|%include ""late.h""|");

      make ("given/top.h",       "#define M 1"           & LF & "#include ""m1.h"""      & LF & "int top (void);");     -- That of the header nearest it,
      make ("given/m1.h",        "#undef M"              & LF & "#define M 2"            & LF & "#include ""m2.h""" & LF & "int m1 (void);");
      make ("given/m2.h",        "#include ""chk.h"""    & LF & "int m2 (void);");
      make ("given/chk.h",       "#if M == 2"            & LF & "int chk2 (void);"       & LF & "#endif");

      check (Lines (to_Draft ([full ("given/top.h")])),
             "%module top_c|%{|#include ""top.h""|%}|%define M 2 %enddef|%import  ""chk.h""     // a function|#undef M|%import  ""m2.h""      // a function|"
           & "%import  ""m1.h""      // a function and a constant|%include ""top.h""|");

      make ("given/rtop.h",      "#define UNTESTED"      & LF & "#include ""ra.h"""      & LF & "int rt (void);");     -- and only those which it tests,
      make ("given/ra.h",        "#ifndef RA_H"          & LF & "#define RA_H"           & LF                          -- so it is not visited again for others.
                               & "#include ""rb.h"""     & LF & "struct RA { int i; };"  & LF & "#endif");
      make ("given/rb.h",        "#include ""ra.h"""     & LF & "int rb (void);");

      check (Lines (to_Draft ([full ("given/rtop.h")])),
             "%module rtop_c|%{|#include ""rtop.h""|%}|%import  ""rb.h""     // a function|%include ""ra.h""|%include ""rtop.h""|");

      make ("given/cyc.h",       "#ifndef CYC_H"         & LF & "#define CYC_H"        & LF     -- Not its own guard, from a header which it includes.
                               & "#include ""cyc_mid.h""" & LF & "int cyc (void);"   & LF & "#endif");
      make ("given/cyc_mid.h",   "#include ""cyc.h"""    & LF & "int cyc_mid (void);");

      check (Lines (to_Draft ([full ("given/cyc.h")])),
             "%module cyc_c|%{|#include ""cyc.h""|%}|%import  ""cyc_mid.h""     // a function|%include ""cyc.h""|");

      make ("given/intr.h",      "#define externalref extern"  & LF & "#define EXTRA extern"  & LF     -- One which its code uses, but does not define,
                               & "#include ""corew.h"""        & LF & "externalref int intr;");      -- as Xt's Intrinsic.h, ahead of Core.h,
      make ("given/corew.h",     "externalref int core_class;" & LF                                   -- but not one which only the bodies of its
                               & "#define CORE_REF(x) EXTRA x");                                      -- macros name, as they may be expanded elsewhere.

      check (Lines (to_Draft ([full ("given/intr.h")])),
             "%module intr_c|%{|#include ""intr.h""|%}|%define externalref extern %enddef|%import  ""corew.h""     // a variable|"
           & "#undef externalref|%include ""intr.h""|");

      make ("given/fwd.h",       "#define NODE(N) struct N##Node;" & LF & "#include ""nodes.inc"""      & LF     -- So is one which but the body of a macro
                               & "#undef NODE"                    & LF & "int fwd (void);");                   -- names, where its code expands that, as
      make ("given/nodes.inc",   "#ifndef LEAF"                    & LF & "#  define LEAF(N) NODE (N)"  & LF     -- clang's DeclNodes.inc, after ASTFwd.h
                               & "#endif"                         & LF & "LEAF (Leaf)"                 & LF     -- defines its DECL.
                               & "#undef LEAF");

      check (Lines (to_Draft ([full ("given/fwd.h")])),
             "%module fwd_c|%{|#include ""fwd.h""|%}|#define NODE(N) struct N##Node;|%import  ""nodes.inc""     // nothing|#undef NODE|"
           & "%include ""fwd.h""|");

      make ("given/kinds.h",     "enum Kind {"                     & LF & "#define KIND(N) N##_kind,"      & LF     -- A macro which a header leaves to an
                               & "#include ""kinds.def"""        & LF & "};"                             & LF     -- include to undefine, as clang's
                               & "int kinds (void);"             & LF & "#define KIND(N) int is_##N (void);" & LF     -- TypeBase.h does to its X-macro
                               & "#include ""kinds.def"""        & LF & "static int (*table[]) (void) = {"   & LF     -- files, is undefined after it, so
                               & "#define KIND(N) is_##N,"       & LF & "#include ""kinds.def"""         & LF     -- that one placed after it is given
                               & "};");                                                                              -- its own.
      make ("given/kinds.def",   "KIND (one)"                      & LF & "#undef KIND");

      check (Lines (to_Draft ([full ("given/kinds.h")])),
             "%module kinds_c|%{|#include ""kinds.h""|%}|%include ""kinds.h""|#undef KIND|#define KIND(N) int is_##N (void);|"
           & "%include ""kinds.def""|#undef KIND|");

      make ("given/meta.h",      "enum Kind {"                     & LF & "#define LEAF(N) N##_kind,"      & LF     -- An include which undefines a macro
                               & "#include ""meta.def"""         & LF & "};"                             & LF     -- ends its definition, though the draft
                               & "#define NODE(N) struct N;"     & LF & "#include ""meta.def"""          & LF     -- does not follow it, as within an
                               & "int meta (void);");                                                                -- enumeration, as LLVM's Metadata.h
      make ("given/meta.def",    "#ifndef NODE"                    & LF & "#define NODE(N)"                & LF     -- has it of Metadata.def, whose
                               & "#endif"                         & LF & "#ifndef LEAF"                   & LF     -- MDStringKind, after its 'class
                               & "#define LEAF(N) NODE (N)"       & LF & "#endif"                         & LF     -- MDString;', stopped swig4ada.
                               & "LEAF (Leaf)"                    & LF & "#undef LEAF"                    & LF
                               & "#undef NODE");

      check (Lines (to_Draft ([full ("given/meta.h")])),
             "%module meta_c|%{|#include ""meta.h""|%}|%include ""meta.h""|#undef LEAF|#undef NODE|#define NODE(N) struct N;|"
           & "%include ""meta.def""|#undef NODE|");

      make ("given/xtop.h",      "#define XREF extern"    & LF & "#include ""xmid.h"""   & LF & "int xt (void);");     -- So is one which a header further
      make ("given/xmid.h",      "#include ""xleaf.h"""   & LF & "int xm (void);");                                    -- up has defined,
      make ("given/xleaf.h",     "XREF int xl;");

      check (Lines (to_Draft ([full ("given/xtop.h")])),
             "%module xtop_c|%{|#include ""xtop.h""|%}|%define XREF extern %enddef|%import  ""xleaf.h""     // a variable|#undef XREF|"
           & "%import  ""xmid.h""      // a function|%include ""xtop.h""|");

      make ("given/dtop.h",      "#define DREF extern"    & LF & "#include ""dmid.h"""   & LF & "int dt (void);");     -- the nearest definition of it,
      make ("given/dmid.h",      "#undef DREF"            & LF & "#define DREF const"    & LF
                               & "#include ""dleaf.h"""   & LF & "int dm (void);");
      make ("given/dleaf.h",     "DREF int dl;");

      check (Lines (to_Draft ([full ("given/dtop.h")])),
             "%module dtop_c|%{|#include ""dtop.h""|%}|%define DREF const %enddef|%import  ""dleaf.h""     // a variable|#undef DREF|"
           & "%import  ""dmid.h""      // a function|%include ""dtop.h""|");

      make ("given/stop.h",      "#define SAME extern"    & LF & "#include ""sleaf.h"""  & LF & "int st (void);");     -- but not one which the header
      make ("given/sleaf.h",     "#undef SAME"            & LF & "#define SAME extern"   & LF & "SAME int sl;");       -- defines itself.

      check (Lines (to_Draft ([full ("given/stop.h")])),
             "%module stop_c|%{|#include ""stop.h""|%}|%import  ""sleaf.h""     // a variable|%include ""stop.h""|");

      make ("given/utop.h",      "#define USED int"   & LF & "#include ""ua.h"""     & LF & "int ut (void);");     -- Nor is one which uses it
      make ("given/ua.h",        "#ifndef UA_H"       & LF & "#define UA_H"          & LF                          -- visited again for it.
                               & "#include ""ub.h"""  & LF & "struct UA { USED i; };" & LF & "#endif");
      make ("given/ub.h",        "#include ""ua.h"""  & LF & "int ub (void);");

      check (Lines (to_Draft ([full ("given/utop.h")])),
             "%module utop_c|%{|#include ""utop.h""|%}|%import  ""ub.h""     // a function|%define USED int %enddef|%include ""ua.h""|"
           & "#undef USED|%include ""utop.h""|");
   end given_Macros_Test;



   procedure in_Declaration_Test
   --
   -- A header which another includes within the braces of a declaration is a part of it, as
   -- LLVM's Attributes.inc is of 'enum AttrKind', so it is not put in as a header of its own.
   --
   is
   begin
      make ("decl/attrs.h",      "#include ""base.h"""   & LF
                               & "enum Kind {"           & LF & "#define ATTR(x) x," & LF & "#include ""attrs.inc""" & LF & "#undef ATTR" & LF
                               & "  LAST };"             & LF
                               & "extern ""C"" {"        & LF & "#include ""c_part.h""" & LF & "}" & LF     -- Those of 'extern "C"' do not count.
                               & "base_t f (enum Kind k);");
      make ("decl/attrs.inc",    "ATTR(A)" & LF & "ATTR(B)");
      make ("decl/base.h",       "typedef int base_t;");
      make ("decl/c_part.h",     "int c_f (void);");

      check (Lines (to_Draft ([full ("decl/attrs.h")])),
             "%module attrs_c|%{|#include ""attrs.h""|%}|%import  ""base.h""       // nothing|%import  ""c_part.h""     // a function|"
           & "%include ""attrs.h""|");
   end in_Declaration_Test;



   function module_From (Name : in String;   Options : in String := "") return swig4ada_GUI.Module.item
   is (swig4ada_GUI.Module.to_Module (full (Name), Options));



   procedure Standard_Test
   --
   -- swig4ada is given the least standard of the language under which it sees the fewest
   -- '#error's of the headers, as a library may need a later one than its own, else that which
   -- the compiler of the wrapper has of itself.
   --
   is
      function Options_of (Name : in String) return String
      is
         the_Draft : constant Item    := to_Draft ([full ("std/" & Name)]);
         Comment   : constant Natural := Index (the_Draft.Text, "// swig4ada is given -std=");
         Folder    : constant String  := " -I" & full ("std");
         Options   : constant String  := to_String (the_Draft.Options);
      begin
         assert ((Comment /= 0) = (Index (the_Draft.Options, "-std=") /= 0),   "the draft should tell of the standard which it gives ... failed !");
         return Options (Options'First .. Options'Last - Folder'Length);
      end Options_of;

   begin
      make ("std/lang.hpp",     "#if defined (_MSVC_LANG)"   & LF & "#define LANG _MSVC_LANG" & LF     -- As gtest tells the version of C++,
                              & "#elif defined (__cplusplus)" & LF & "#define LANG __cplusplus" & LF & "#endif" & LF
                              & "#if LANG < 201402L"          & LF & "#error ""C++14 is needed""" & LF & "#endif");
      make ("std/user.hpp",     "#include ""lang.hpp"""     & LF & "int user (void);");
      make ("std/late.hpp",     "#include ""lang.hpp"""     & LF & "#if __cplusplus >= 201703L" & LF & "#error ""not C++17""" & LF & "#endif");
      make ("std/always.hpp",   "#error ""always""");
      make ("std/plain.hpp",    "int plain (void);");

      check (Options_of ("user.hpp"),     "-c++ -std=c++14");     -- in a header which it includes,
      check (Options_of ("late.hpp"),     "-c++ -std=c++14");     -- and not where a later standard has more.
      check (Options_of ("always.hpp"),   ada.Strings.fixed.trim ("-c++ " & own_Standard (True), ada.Strings.Right));     -- Not where none has fewer, but the compiler's own,
      check (Options_of ("plain.hpp"),    ada.Strings.fixed.trim ("-c++ " & own_Standard (True), ada.Strings.Right));     -- as where there is none.

      assert (own_Standard (True) /= "",   "g++ should have a later standard of its own than C++98 ... failed !");

      make ("std/both.hpp",     "#include ""always.hpp"""   & LF & "#include ""lang.hpp""");

      check (Options_of ("both.hpp"),     "-c++ -std=c++14");     -- The fewest, where one is under any.

      make ("std/newer.hpp",    "#if __cplusplus >= 201402L" & LF & "int newer (void);" & LF & "#endif");     -- The headers are read under it, as the comment of an '%import' tells.
      make ("std/needs.hpp",    "#include ""lang.hpp"""     & LF & "#include ""newer.hpp""" & LF & "int needs (void);");

      check (Lines (to_Draft ([full ("std/needs.hpp")])),
             "%module needs_c|%{|#include ""needs.hpp""|%}|%import  ""lang.hpp""      // nothing|%import  ""newer.hpp""     // a function|%include ""needs.hpp""|");

      make ("std/atomic.h",     "#if __STDC_VERSION__ >= 201112L" & LF & "int atomic (void);" & LF     -- As Python's pyatomic.h,
                              & "#elif defined (_MSC_VER)"        & LF & "int msc (void);"    & LF
                              & "#else"                           & LF & "#error ""no atomics""" & LF & "#endif");
      make ("std/c99.h",        "#if !(defined (__STDC_VERSION__) && __STDC_VERSION__ >= 199901L)" & LF & "#error ""C99 is needed""" & LF & "#endif");
      make ("std/maybe.h",      "#ifdef SOME_OPTION" & LF & "#error ""not with SOME_OPTION""" & LF & "#endif"     -- Not one which it is not sure to see.
                              & LF & "#if __STDC_VERSION__ < 201112L" & LF & "int old (void);" & LF & "#endif");
      make ("std/given.h",      "#define OWN_ATOMICS" & LF & "#include ""guarded.h""");     -- One which the draft defines a macro around,
      make ("std/guarded.h",    "#if !defined (OWN_ATOMICS) && __STDC_VERSION__ < 201112L" & LF & "#error ""C11 is needed""" & LF & "#endif");

      check (Options_of ("atomic.h"),   "-std=c11");
      check (Options_of ("c99.h"),      "-std=c99");
      check (Options_of ("maybe.h"),    own_Standard (False));
      check (Options_of ("given.h"),    own_Standard (False));     -- as that is how it is read,

      make ("std/cfg.h",        "#define HAVE_ATOMICS 1");     -- as are those which a header ahead of it defines.
      make ("std/uses.h",       "#include ""cfg.h""" & LF & "#if !defined (HAVE_ATOMICS) && __STDC_VERSION__ < 201112L" & LF & "#error ""C11 is needed""" & LF & "#endif");

      check (Options_of ("uses.h"),     own_Standard (False));

      make ("std/later.h",      "#if !defined (LATER) && __STDC_VERSION__ < 201112L" & LF & "#error ""C11 is needed""" & LF & "#endif" & LF & "#define LATER 1");

      check (Options_of ("later.h"),    "-std=c11");     -- But not one which it defines after.

      make ("std/old.h",        "int old (void);");     -- Not where a module has one, with which the draft is read as the module is.
      make ("std/old.i",        "%module old_c" & LF & "%include ""old.h""");

      check (to_String (to_Draft (Headers => [full ("std/atomic.h")],
                                  Modules => [module_From ("std/old.i", "-std=c99")]).Options),
             "-I" & full ("std") & " -std=c99");

      check (to_String (to_Draft (Headers => [full ("std/atomic.h")],     -- And whether the exceptions of C++ reach Ada, as a module
                                  Modules => [module_From ("std/old.i", "-c++ -cpp-exceptions -std=c++17")]).Options),     -- and one which
             "-c++ -I" & full ("std") & " -cpp-exceptions -std=c++17");                                                     -- imports it must be generated alike.
   end Standard_Test;



   procedure Platform_Test
   --
   -- The macros of the platform which clear an '#error', as gcc defines them, are defined ahead
   -- of the headers, as swig4ada defines no macro of a compiler.
   --
   is
      Platform : constant swig4ada_GUI.Header.Definition_Map := swig4ada_GUI.Compiler.platform_Macros;
      Order    : constant String  := Platform ("__BYTE_ORDER__");                 -- '__BYTE_ORDER__ __ORDER_LITTLE_ENDIAN__', or as the platform has it.
      Named    : constant String  := Order (Order'First + 15 .. Order'Last);       -- The macro which its body names.
      Systems  : constant swig4ada_GUI.Filenames.Vector := ["__linux__", "__APPLE__", "__FreeBSD__", "_WIN32"];

      Text     : unbounded_String;


      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

   begin
      make ("plat/order.h",   "#if defined (__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__" & LF & "#define LITTLE 1" & LF     -- As Qt's qprocessordetection.h,
                            & "#elif defined (__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__"  & LF & "#define BIG 1"    & LF
                            & "#else" & LF & "#error ""Unable to determine byte order!""" & LF & "#endif" & LF
                            & "#ifdef __linux__"  & LF & "int on_linux (void);" & LF & "#endif" & LF                                      -- but not one which no '#error' needs,
                            & "#ifndef __GNUC__"  & LF & "#error ""not gcc"""   & LF & "#endif" & LF                                      -- nor one of the compiler.
                            & "int order (void);");
      make ("plat/again.h",   "#if !defined (__BYTE_ORDER__)" & LF & "#error ""no order""" & LF & "#endif" & LF & "int again (void);" & LF
                            & "#ifdef __BYTE_ORDER__" & LF & "int ordered (void);" & LF & "#endif");     -- The comments count with them too.
      make ("plat/top.h",     "#include ""order.h""" & LF & "#include ""again.h""" & LF & "int top (void);");

      Text := to_Draft ([full ("plat/top.h")]).Text;     -- Which the layout has, as they are of the data.

      assert (has ("%define " & Order & " %enddef"),                                 "'%define " & Order & " %enddef' should be in the draft ... failed !");     -- Not as a constant of the module,
      assert (has ("%define " & Platform (Named) & " %enddef"),                      "'%define " & Platform (Named) & " %enddef' should be in the draft ... failed !");     -- with what its body names,
      assert (Count (Text, "define __BYTE_ORDER__") = 1,                             "it should be defined once ... failed !");                                     -- once.
      assert (Index (Text, """again.h""     // 2 functions") /= 0,                    "the comment of again.h should count 2 functions ... failed !");

      for Each of swig4ada_GUI.Filenames.Vector' (["__linux__", "__GNUC__"])
      loop
         assert (Index (Text, "define " & Each) = 0,   Each & " should not be defined ... failed !");
      end loop;

      make ("plat/sys.h",     "#if !defined (__linux__) && !defined (__APPLE__) && !defined (__FreeBSD__) && !defined (_WIN32)" & LF     -- As Qt's
                            & "#error ""Qt has not been ported to this OS""" & LF & "#endif" & LF                                     -- qsystemdetection.h.
                            & "int sys (void);");

      Text := to_Draft ([full ("plat/sys.h")]).Text;

      assert (Index (Text, "// these of the platform, as gcc defines them.") /= 0,   "the draft should tell why it defines them ... failed !");

      for Each of Systems
      loop
         assert ((Index (Text, "define " & Each & " ") /= 0) = Platform.contains (Each),   Each & " should be defined as gcc does ... failed !");
      end loop;

      make ("plat/gnu.h",     "#ifndef __GNUC__" & LF & "#error ""not gcc""" & LF & "#endif" & LF & "#ifdef __linux__" & LF & "int on_linux (void);" & LF & "#endif");

      Text := to_Draft ([full ("plat/gnu.h")]).Text;

      assert (Index (Text, "#define") = 0 and Index (Text, "%define") = 0,   "none should be defined where none clears an #error ... failed !");
   end Platform_Test;



   procedure platform_Option_Test
   --
   -- Where swig4ada knows '-platform-macros', which defines gcc's macros of the platform, the
   -- draft gives it that, in place of defining those which the headers need, but for those
   -- which it does not define, as the limits of <float.h>. A script stands in for swig4ada,
   -- which defines some of them.
   --
   is
      Folder    : constant String := full ("po_bin");
      the_Draft : Item;
      Text      : unbounded_String;
      Options   : unbounded_String;
   begin
      make ("po_bin/swig4ada", "#!/bin/sh"                                              & LF
                             & "case "" $* "" in *"" -compiler-macros ""*) exit 1;; esac" & LF     -- As one which knows it not.
                             & "for Each; do Probe=$Each; done"                         & LF     -- The last argument, as Compiler.swig_platform_Macros gives it.
                             & "sed -e 's/@ __SIZEOF_LONG__$/@ 8/'                      \" & LF
                             & "    -e 's/@ __BYTE_ORDER__$/@ __ORDER_LITTLE_ENDIAN__/' \" & LF
                             & "    -e 's/@ __ORDER_LITTLE_ENDIAN__$/@ 1234/'           \" & LF
                             & "    -e 's/@ __ORDER_BIG_ENDIAN__$/@ 4321/'              \" & LF
                             & "    -e 's/@ __linux__$/@ 1/'                            \" & LF
                             & "    -e 's/@ UINTPTR_MAX$/@ 0xffffffffffffffffUL/'       \" & LF
                             & "    -e 's/@ UINT32_MAX$/@ 0xffffffffU/' ""$Probe""");
      GNAT.OS_Lib.set_Executable (Folder & "/swig4ada");
      ada.Environment_Variables.set ("PATH", Folder & ":" & to_String (prior_Path));

      make ("po/order.h",   "#if defined (__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__" & LF & "#define LITTLE 1" & LF
                          & "#elif defined (__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__"  & LF & "#define BIG 1"    & LF
                          & "#else" & LF & "#error ""Unable to determine byte order!""" & LF & "#endif" & LF
                          & "#ifdef __linux__" & LF & "int on_linux (void);" & LF & "#endif" & LF
                          & "int order (void);");
      make ("po/lim.h",     "#ifndef UINT32_MAX" & LF & "#error ""no UINT32_MAX""" & LF & "#endif" & LF     -- As LLVM's DataTypes.h,
                          & "#ifndef FLT_RADIX"  & LF & "#error ""no FLT_RADIX"""  & LF & "#endif" & LF     -- and boost's cstdfloat_types.hpp.
                          & "#include <stdint.h>" & LF & "#include <float.h>" & LF
                          & "#if __SIZEOF_LONG__ == 8" & LF & "int wide (void);" & LF & "#endif");
      make ("po/top.h",     "#include ""order.h""" & LF & "#include ""lim.h""" & LF & "int top (void);");
      make ("po/base.i",    "%module base_c");
      make ("po/ptr.h",     "#include <stdio.h>" & LF & "#ifdef UINTPTR_MAX" & LF & "typedef uintptr_t uptr;" & LF & "#endif" & LF     -- As rhash.h.
                          & "#ifdef UINT32_MAX"  & LF & "int sized (void);" & LF & "#endif" & LF
                          & "int ptr (void);");

      the_Draft := to_Draft ([full ("po/top.h")], Modules => [module_From ("po/base.i", "-platform-macros -DX")]);
      Text      := the_Draft.Text;
      Options   := the_Draft.Options;

      declare
         Undone : constant String := to_String (to_Draft ([full ("po/ptr.h"), full ("po/lim.h")]).Text);     -- The second includes <stdint.h>,
         Kept   : constant String := to_String (to_Draft ([full ("po/ptr.h")]).Text);                         -- which the first does not.
      begin
         assert (ada.Strings.fixed.Index (Kept, LF & "#undef UINTPTR_MAX" & LF)    /= 0,   "a limit which the system's headers which they include do not define should be undefined ... failed !");
         assert (ada.Strings.fixed.Index (Kept, "#undef UINT32_MAX")                /= 0,   "so should one which is tested in a part which swig4ada sees ... failed !");
         assert (ada.Strings.fixed.Index (Kept, "// swig4ada defines these limits") /= 0,   "and the draft should tell why ... failed !");
         assert (ada.Strings.fixed.Index (Undone, "#undef")                          = 0,   "but not one which they define ... failed !");
      end;

      ada.Environment_Variables.set ("PATH", to_String (prior_Path));

      assert (Count (Options, "-platform-macros") = 1,                                    "swig4ada should be given -platform-macros once ... failed !");     -- Though the module has it too,
      assert (Index (Options, "-DX") /= 0,                                                "and the module's other options ... failed !");
      assert (Index (Text, "// swig4ada is given -platform-macros") /= 0,                  "the draft should tell why ... failed !");

      for Each of swig4ada_GUI.Filenames.Vector' (["__BYTE_ORDER__", "__ORDER_LITTLE_ENDIAN__", "__ORDER_BIG_ENDIAN__", "__linux__", "UINT32_MAX", "__SIZEOF_LONG__"])
      loop
         assert (Index (Text, "define " & Each) = 0,   Each & " should not be defined by the draft ... failed !");
      end loop;

      assert (Index (Text, "define FLT_RADIX ") /= 0,                                     "a limit which swig4ada does not define should be ... failed !");
      assert (Index (Text, """order.h""     // 2 functions") /= 0,                         "the comment of order.h should count on_linux too ... failed !");
      assert (Index (Text, """lim.h""       // a function") /= 0,                          "the comment of lim.h should count wide ... failed !");
   end platform_Option_Test;



   procedure Library_Test
   --
   -- Where swig4ada, given '-compiler-macros', defines the macros of the compiler's C++ library
   -- at an '#include' of one of its headers, as since a8b67151, a header which tests them is read
   -- so: an include which swig4ada then does not see is not followed, and one which it is sure
   -- to see is, and the values which they decide hold for the headers after it, as boost
   -- parser's config.hpp, whose BOOST_PARSER_USE_CONCEPTS is 1 where <iterator> defines
   -- __cpp_lib_concepts. Scripts stand in for swig4ada, of which one tells that <iterator> is of
   -- the library, and defines __cpp_lib_concepts, and the other knows no header of it.
   --
   is
      use ada.Strings.fixed;


      function Draft_of (Folder : in String;   Library : in Boolean;   from_Start : in Boolean := False) return String
      --
      -- With from_Start, the stand-in defines __cpp_lib_concepts from the start too, as swig4ada
      -- does of the headers which every wrapper includes (<type_traits>), which the reading
      -- without the library must not have.
      --
      is
         Start : constant String := (if from_Start then ";s/@ __cpp_lib_concepts$/@ 202002L/" else "");
      begin
         make (Folder & "/swig4ada", "#!/bin/sh"                                                                     & LF
                                   & "for Each; do Probe=$Each; done"                                                & LF
                                   & "case "" $* "" in *"" -compiler-macros ""*) Own='s/@ __GNUC__$/@ 1/" & Start & "';; *) Own='s/^$//';; esac" & LF
                                   & "sed -e 's/@ __linux__$/@ 1/' -e ""$Own"""
                                   & (if Library then " -e 's/^@@ ""iterator"" @ swig4ada_GUI_library$/@@ ""iterator"" @ 1/'"
                                                    & " -e 's/^\(@@ ""iterator"" @@@.*\) __cpp_lib_concepts @@@/\1 202002L @@@/'"
                                                 else "")
                                   & " ""$Probe""");
         GNAT.OS_Lib.set_Executable (full (Folder & "/swig4ada"));
         ada.Environment_Variables.set ("PATH", full (Folder) & ":" & to_String (prior_Path));

         return Text : constant String := to_String (to_Draft ([full ("cl/text.hpp")]).Text)
         do
            ada.Environment_Variables.set ("PATH", to_String (prior_Path));
         end return;
      end Draft_of;


      function has (Text : in String;   Name : in String) return Boolean
      --
      -- Whether a line of the Text which is not a comment names the header.
      --
      is
         First : Positive := Text'First;
         Last  : Natural;
      begin
         while First <= Text'Last
         loop
            Last := Index (Text (First .. Text'Last), [1 => LF]);
            Last := (if Last = 0 then Text'Last else Last - 1);

            if         Index (Text (First .. Last), Name) /= 0
              and then Index (Text (First .. Last), "//")  /= First
            then
               return True;
            end if;

            First := Last + 2;
         end loop;

         return False;
      end has;

   begin
      make ("cl/config.hpp",   "#ifndef CL_CONFIG_HPP"                                       & LF
                             & "#define CL_CONFIG_HPP"                                       & LF
                             & "#include <iterator>"                                         & LF
                             & "#if defined (__cpp_lib_concepts) && !defined (CL_NO_CONCEPTS)" & LF
                             & "#define CL_USE_CONCEPTS 1"                                   & LF
                             & "#else"                                                       & LF
                             & "#define CL_USE_CONCEPTS 0"                                   & LF
                             & "#endif"                                                      & LF
                             & "#if defined (__cpp_lib_concepts) && CL_USE_CONCEPTS"         & LF
                             & "#include ""modern.hpp"""                                     & LF
                             & "#else"                                                       & LF
                             & "#include ""fallback.hpp"""                                   & LF
                             & "#endif"                                                      & LF
                             & "#endif");
      make ("cl/text.hpp",     "#include ""config.hpp"""                                     & LF
                             & "#if CL_USE_CONCEPTS"                                         & LF
                             & "#include ""ranges.hpp"""                                     & LF
                             & "#else"                                                       & LF
                             & "#include ""subrange.hpp"""                                   & LF
                             & "#endif"                                                      & LF
                             & "class text {};");
      make ("cl/modern.hpp",   "class modern {};");
      make ("cl/fallback.hpp", "#include ""text.hpp""" & LF & "class fallback {};");
      make ("cl/ranges.hpp",   "class ranges {};");
      make ("cl/subrange.hpp", "class subrange {};");

      declare
         Text : constant String := Draft_of ("cl_lib_bin", Library => True);
      begin
         assert (has (Text, "modern.hpp") and then not has (Text, "fallback.hpp"),   "config.hpp's include should be that which <iterator> makes seen ... failed !" & LF & Text);
         assert (has (Text, "ranges.hpp") and then not has (Text, "subrange.hpp"),   "and text.hpp's that which config.hpp's macro so makes ... failed !" & LF & Text);
         assert (Index (Text, "%define CL_USE_CONCEPTS") = 0,                         "whose value should not be defined around a header ... failed !" & LF & Text);
         assert (Index (Text, "config.hpp", From => Index (Text, "SWIG does not follow"))
                   < Index (Text, "text.hpp",   From => Index (Text, "SWIG does not follow")),   "and config.hpp should come ahead of text.hpp ... failed !" & LF & Text);
      end;

      declare
         Text : constant String := Draft_of ("cl_start_bin", Library => True, from_Start => True);
      begin
         assert (has (Text, "modern.hpp") and then not has (Text, "fallback.hpp"),   "a macro of the library defined from the start should not hide what <iterator> decides ... failed !" & LF & Text);
         assert (has (Text, "ranges.hpp") and then not has (Text, "subrange.hpp"),   "nor what config.hpp so decides ... failed !" & LF & Text);
      end;

      declare
         Text : constant String := Draft_of ("cl_none_bin", Library => False);
      begin
         assert (not has (Text, "modern.hpp") and then has (Text, "fallback.hpp"),   "without the library, the other should be followed ... failed !" & LF & Text);
      end;
   end Library_Test;



   procedure compiler_Option_Test
   --
   -- Where swig4ada knows '-compiler-macros', which defines gcc's macros of the compiler and of
   -- the platform, the draft gives it that, in place of '-platform-macros', with the version of
   -- the gcc which compiles the wrapper where swig4ada's differs, and reads the headers so. A
   -- script stands in for swig4ada, whose gcc is of version 1.
   --
   is
      Folder    : constant String := full ("co_bin");
      the_Draft : Item;
      Text      : unbounded_String;
      Options   : unbounded_String;
   begin
      make ("co_bin/swig4ada", "#!/bin/sh"                                                                     & LF
                             & "for Each; do Probe=$Each; done"                                                & LF
                             & "case "" $* "" in *"" -compiler-macros ""*) Own='s/@ __GNUC__$/@ 1/';; *) Own='s/^$//';; esac" & LF
                             & "sed -e 's/@ __linux__$/@ 1/' -e ""$Own"" ""$Probe""");
      GNAT.OS_Lib.set_Executable (Folder & "/swig4ada");
      ada.Environment_Variables.set ("PATH", Folder & ":" & to_String (prior_Path));

      make ("co/gnu.h",  "#if defined (__GNUC__) && __GNUC__ >= 4" & LF & "int for_gcc (void);" & LF & "#endif" & LF
                       & "int any (void);");
      make ("co/top.h",  "#include ""gnu.h""" & LF & "int top (void);");
      make ("co/base.i", "%module base_c");

      the_Draft := to_Draft ([full ("co/top.h")], Modules => [module_From ("co/base.i", "-platform-macros -DX")]);
      Text      := the_Draft.Text;
      Options   := the_Draft.Options;

      ada.Environment_Variables.set ("PATH", to_String (prior_Path));

      assert (Index (Options, "-compiler-macros -D__GNUC__=") /= 0,                     "swig4ada should be given -compiler-macros, with gcc's version ... failed !");
      assert (Count (Options, "-platform-macros") = 0,                                  "and not -platform-macros, though the module has it ... failed !");
      assert (Index (Options, "-DX") /= 0,                                              "but the module's other options ... failed !");
      assert (Index (Text, "// swig4ada is given -compiler-macros") /= 0,                "the draft should tell why ... failed !");
      assert (Index (Text, """gnu.h""     // 2 functions") /= 0,                           "the comment of gnu.h should count for_gcc too ... failed !");
   end compiler_Option_Test;



   procedure Declaring_Test
   --
   -- A macro which a header uses where only a macro may be, and which the system's headers or
   -- another library's define as attributes, is defined ahead of the headers as gcc defines it,
   -- less those, as swig4ada reads neither: glibc's '__BEGIN_DECLS' and '__THROW'.
   --
   is
      Text : unbounded_String;


      function System (is_CPP : in Boolean) return swig4ada_GUI.Header.Definition_Map
      is (swig4ada_GUI.Compiler.included_Macros (["sys/cdefs.h"], is_CPP, Options => ""));

      function Line (Name : in String;   is_CPP : in Boolean := False) return String
      is (swig4ada_GUI.Module.define_Line (swig4ada_GUI.Header.declaring_Definition (System (is_CPP) (Name), System (is_CPP))));

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

      function Comment return Natural
      is (Index (Text, "// swig4ada reads no header of the system nor of another library, and defines no macro of a"));

   begin
      make ("dec/api.h",    "#include <sys/cdefs.h>"                                            & LF
                          & "#define OWN_API"                                                   & LF
                          & "#ifndef __attribute_pure__"                                        & LF     -- As gcc does, after sys/cdefs.h.
                          & "#define __attribute_pure__"                                        & LF
                          & "#endif"                                                            & LF
                          & "int pure (void) __attribute_pure__;"                               & LF
                          & "__BEGIN_DECLS"                                                     & LF
                          & "OWN_API int own (void) __THROW;"                                   & LF
                          & "extern int api (const char *s) __THROW __nonnull ((1)) __wur;"    & LF
                          & "#if __GLIBC__ > 1"                                                 & LF
                          & "int glibc (void);"                                                 & LF
                          & "#endif"                                                            & LF
                          & "__END_DECLS");

      Text := to_Draft ([full ("dec/api.h")]).Text;

      assert (Comment /= 0,                                        "the draft should tell why it defines them ... failed !");
      assert (Line ("__THROW") = "#define __THROW",                "__THROW should be but attributes in C ... failed !");
      assert (has (Line ("__BEGIN_DECLS")),                        "__BEGIN_DECLS should be defined ... failed !");
      assert (has (Line ("__END_DECLS")),                          "__END_DECLS should be defined ... failed !");     -- Though it is not odd.
      assert (has (Line ("__THROW")),                              "__THROW should be defined ... failed !");
      assert (has (Line ("__nonnull")),                            "__nonnull should be defined ... failed !");
      assert (has (Line ("__wur")),                                "__wur should be defined ... failed !");
      assert (Index (Text, "__GLIBC__") = 0,                       "a macro of a value should not ... failed !");
      assert (Index (Text, "define OWN_API") = 0,                  "one which the header defines should not ... failed !");
      assert (Index (Text, "define __attribute_pure__") = 0,       "nor one which gcc does too ... failed !");
      assert (Comment < Index (Text, "%include ""api.h"""),        "they should be ahead of the headers ... failed !");

      make ("dec/api.i",    "%module api_c");

      Text := to_Draft (Headers => [full ("dec/api.h")],
                        Modules => [module_From ("dec/api.i", "-D__wur=")]).Text;
      assert (Index (Text, "define __wur") = 0,                    "one of the options should not ... failed !");
      assert (has (Line ("__THROW")),                              "the others should be ... failed !");

      make ("dec/cpp.h",    "#include <sys/cdefs.h>"            & LF
                          & "__BEGIN_DECLS"                     & LF
                          & "class C { public: int f (); };"    & LF
                          & "__END_DECLS");

      Text := to_Draft ([full ("dec/cpp.h")]).Text;
      assert (Line ("__BEGIN_DECLS", is_CPP => True) = "%define __BEGIN_DECLS extern ""C"" { %enddef",   "it should be extern ""C"" in C++ ... failed !");
      assert (has (Line ("__BEGIN_DECLS", is_CPP => True)),                                             "and be defined so ... failed !");

      make ("dec/plain.h",  "#include <sys/cdefs.h>"     & LF                    -- Where the header defines each which is odd, or none
                          & "#define __THROW"            & LF                    -- is, gcc is not asked, so __END_DECLS, which is not
                          & "int plain (void) __THROW;"  & LF                    -- odd, is left.
                          & "__END_DECLS");
      make ("dec/none.h",   "#include <sys/cdefs.h>" & LF & "int none (void);");
      make ("dec/known.h",  "#include <sys/cdefs.h>" & LF & "#define MY_API" & LF & "size_t MY_API known (void);" & LF & "__END_DECLS");     -- Nor where it
      make ("dec/pair.h",   "#include <sys/cdefs.h>" & LF & "__wur size_t pair (void);");                                                       -- defines one of a
                                                                                                                                                -- pair, but else.
      assert (Index (to_Draft ([full ("dec/known.h")]).Text, "define __") = 0,   "where the header defines one of the pair, none should be ... failed !");
      assert (Index (to_Draft ([full ("dec/pair.h")]) .Text, "define __wur") /= 0,   "where it does not, __wur should be ... failed !");

      make ("dec/top.h",    "#include <sys/cdefs.h>" & LF & "#include ""part.h""" & LF & "__BEGIN_DECLS" & LF & "int top (void);" & LF & "__END_DECLS");
      make ("dec/part.h",   "#ifdef __BEGIN_DECLS" & LF & "int part (void);" & LF & "#endif");

      assert (Index (to_Draft ([full ("dec/top.h")]).Text, "%import  ""part.h""     // a function") /= 0,     -- Which swig4ada now sees.
              "the comment of an %import should count with them ... failed !");

      make ("dec/hid.h",    "#include <sys/cdefs.h>" & LF & "#ifndef HID_OFF" & LF & "__wur int hid (void);" & LF & "#endif" & LF & "int vis (void);");
      make ("dec/hid.i",    "%module hid_c");

      assert (Index (to_Draft ([full ("dec/hid.h")]).Text, "define __wur") /= 0,     -- Where the part is seen,
              "__wur should be defined where its part may be seen ... failed !");
      assert (Index (to_Draft (Headers => [full ("dec/hid.h")],                      -- but not where a macro which hides it
                               Modules => [module_From ("dec/hid.i", "-DHID_OFF")]).Text,     -- is defined ahead.
                     "define __wur") = 0,
              "nor where a macro defined ahead hides it ... failed !");

      make ("dec/opt.h",    "#include <sys/cdefs.h>" & LF & "int opt (void) OPT_ATTR;" & LF & "__END_DECLS");
      make ("dec/opt.i",    "%module opt_c");

      assert (Index (to_Draft (Headers => [full ("dec/opt.h")],                      -- Nor where the options define the name,
                               Modules => [module_From ("dec/opt.i", "-DOPT_ATTR=")]).Text,
                     "define __") = 0,
              "nor where the options define it ... failed !");

      make ("dec/m1.h",     "#include <sys/cdefs.h>" & LF & "int m1 (void) __wur;");
      make ("dec/m2.h",     "#include <sys/cdefs.h>" & LF & "#ifndef M_OFF" & LF & "int m2 (void) __wur;" & LF & "#endif");
      make ("dec/m.i",      "%module m_c");

      assert (Index (to_Draft (Headers => [full ("dec/m1.h"), full ("dec/m2.h")],   -- but where one header has it in a part
                               Modules => [module_From ("dec/m.i", "-DM_OFF")]).Text,     -- which is not seen and another in
                     "define __wur") /= 0,                                                -- one which is, it is.
              "where one header has it where it is seen, it should be ... failed !");

      make ("dec/msc.h",    "#include <sys/cdefs.h>" & LF & "#ifdef _MSC_VER" & LF & "__wur int msc (void);" & LF & "#endif");
      make ("dec/on.h",     "#include <sys/cdefs.h>" & LF & "#define ON" & LF & "#ifdef ON" & LF & "__wur int on (void);" & LF & "#endif");

      assert (Index (to_Draft ([full ("dec/msc.h")]).Text, "define __wur") = 0,     -- Nor where its part needs a macro which nothing defines,
              "nor where its part needs what nothing defines ... failed !");
      assert (Index (to_Draft ([full ("dec/on.h")]) .Text, "define __wur") /= 0,    -- but where a header does.
              "but where a header defines it ... failed !");

      make ("dec/cfg.h",    "#define HAS_CDEFS 1");
      make ("dec/cond.h",   "#include ""cfg.h""" & LF & "#ifdef HAS_CDEFS" & LF & "#include <sys/cdefs.h>" & LF & "#endif" & LF & "int cond (void) __wur;");
      make ("dec/maybe.h",  "#ifdef NO_CDEFS" & LF & "#include <sys/cdefs.h>" & LF & "#endif" & LF & "int maybe (void) __wur;");

      assert (Index (to_Draft ([full ("dec/cond.h")]).Text, "define __wur") /= 0,     -- An include on a macro which another header
              "an include on a macro which a header defines should count ... failed !");     -- defines counts, as cogl-types.h's of
      assert (Index (to_Draft ([full ("dec/maybe.h")]).Text, "define __wur") = 0,    -- <glib-object.h>, but not one on a macro
              "but not one on a macro which none defines ... failed !");                    -- which none does.

      assert (Index (to_Draft ([full ("dec/plain.h")]).Text, "define __") = 0,   "where none is odd, none should be ... failed !");
      assert (Index (to_Draft ([full ("dec/none.h")]) .Text, "gcc defines") = 0,  "none should be where none is odd ... failed !");

      -- Nor does gcc undefine them by an include which but undefines macros, as each header of
      -- the other library includes it after its declarations, as upb's do port/undef.inc, whose
      -- UPB_INLINE grpc's '.upb.h' use.
      --
      make ("undo_ext/up/port/def.inc",     "#define UP_INLINE static inline");
      make ("undo_ext/up/port/undef.inc",   "#undef UP_INLINE");
      make ("undo_ext/up/arena.h",          "#include ""up/port/def.inc""" & LF & "UP_INLINE int arena (void);" & LF & "#include ""up/port/undef.inc""");
      make ("undo/gen.h",                   "#include ""up/port/def.inc""" & LF & "UP_INLINE int gen (void);"   & LF & "#include ""up/port/undef.inc""" & LF
                                          & "#include ""up/arena.h""");
      make ("undo/m.i",                     "%module m_c");

      assert (Index (to_Draft (Headers => [full ("undo/gen.h")],
                               Modules => [module_From ("undo/m.i", "-I" & full ("undo_ext"))]).Text,
                     "UP_INLINE static inline") /= 0,
              "a macro which a header of another library undefines but by an include which does nothing else should be defined ... failed !");

      -- An include which the draft does not follow, as a macro which a header ahead defines hides
      -- it (boost's def_params_tail.hpp, whose include of filter_params.hpp
      -- BOOST_MPL_CFG_NO_OWN_PP_PRIMITIVES hides), is read apart for it.
      --
      make ("undo/cfg.h",   "#define NO_OWN 1");
      make ("undo/mid.h",   "#if !defined (NO_OWN)" & LF & "#include ""own.h""" & LF & "#endif" & LF & "int mid (void);");
      make ("undo/own.h",   "int own (void);");
      make ("undo/top.h",   "#include <sys/cdefs.h>" & LF & "#include ""cfg.h""" & LF & "#include ""mid.h""" & LF & "int top (void) __wur;");

      assert (Index (to_Draft ([full ("undo/top.h")]).Text, "define __wur") /= 0,
              "an include which the draft does not follow should be read apart ... failed !");
   end Declaring_Test;



   procedure Called_Test
   --
   -- A macro of another library which a header uses as a declaration, or the start of one, is
   -- defined ahead of the headers as gcc defines it for a compiler which is not GNU C, as
   -- swig4ada reads neither the library nor gcc's macros: GLib's 'G_DEFINE_AUTOPTR_CLEANUP_FUNC'.
   -- So is one which a call of the header's own expands to a call of, as thrust's
   -- 'THRUST_COMPILER_DEPRECATION (C++ 17);' does libcudacxx's _CCCL_PRAGMA.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Text  : unbounded_String;
      Plain : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

      function Comment return Natural
      is (Index (Text, "// swig4ada reads no header of another library, so these, which the headers use where only a macro may be, are"));

   begin
      make ("cl_pc/s4g_oth.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_oth" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                & "Cflags: -I${prefix}/cl_oth");
      make ("cl_oth/s4g_oth.h",   "#ifdef __GNUC__"                                                              & LF     -- Another library,
                                & "#define OTH_CLEANUP(T, f) static inline void oth_free_##T (T *p) { f (p); }"  & LF     -- which defines one
                                & "#else"                                                                        & LF     -- for gcc alone.
                                & "#define OTH_CLEANUP(T, f)"                                                    & LF
                                & "#endif"                                                                       & LF
                                & "#define OTH_DECLARE(T, t) T *t##_new (void); OTH_ALIAS (T)"                   & LF
                                & "#define OTH_ALIAS(T) typedef T T##_alias;"                                    & LF
                                & "#define OTH_EXPORT(type) extern type"                                         & LF
                                & "#define OTH_HIDDEN(T) T oth_hidden_##T;"                                      & LF
                                & "#define OTH_BEGIN"                                                            & LF
                                & "#ifdef __GNUC__"                                                              & LF
                                & "#define OTH_ASSERT(e) _Static_assert (e, ""oth"");"                           & LF
                                & "#else"                                                                        & LF
                                & "#define OTH_ASSERT(e) typedef char oth_assert [(e) ? 1 : -1];"                & LF
                                & "#endif"                                                                       & LF
                                & "#define OTH_EACH(x) int oth_##x;"                                             & LF
                                & "#define OTH_UNUSED(T)");
      make ("cl/use.h",           "#include <s4g_oth.h>"                    & LF
                                & "#define OWN_AVAIL"                       & LF
                                & "#define OWN_DECLARE(T) T own_##T;"       & LF
                                & "typedef struct Thing Thing;"             & LF
                                & "OTH_CLEANUP (Thing, thing_free)"         & LF
                                & "OWN_AVAIL"                               & LF
                                & "OTH_DECLARE (Thing, thing)"              & LF
                                & "OWN_AVAIL int thing_size (void);"        & LF
                                & "OTH_BEGIN"                               & LF
                                & "OTH_DECLARE (Other, other)"              & LF
                                & "OWN_AVAIL int other_size (void);"        & LF
                                & "OTH_EXPORT (int) thing_count (void);"    & LF
                                & "#define OWN_IMPL(e) OTH_ASSERT (e)"      & LF     -- As thrust's THRUST_COMP_DEPR_IMPL,
                                & "#define OWN_CHECK(e) OWN_IMPL (e)"       & LF     -- which its own calls.
                                & "OWN_CHECK (sizeof (int) == 4);"          & LF
                                & "#ifdef OTH_EACH"                         & LF     -- Nor one which it tests, as an X-macro
                                & "#define OWN_ITEM(x) OTH_EACH (x)"        & LF     -- of its includer's.
                                & "#else"                                   & LF
                                & "#define OWN_ITEM(x) int own_##x;"        & LF
                                & "#endif"                                  & LF
                                & "OWN_ITEM (a);"                           & LF
                                & "OWN_DECLARE (int)"                       & LF
                                & "#ifdef _MSC_VER"                         & LF
                                & "OTH_HIDDEN (Thing)"                      & LF
                                & "#endif");
      make ("cl/plain.h",         "#include <s4g_oth.h>" & LF & "int plain (void);");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("cl_pc"));
      Text  := to_Draft ([full ("cl/use.h")])  .Text;
      Plain := to_Draft ([full ("cl/plain.h")]).Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (Comment /= 0,                                                         "the draft should tell why it defines them ... failed !");
      assert (has ("#define OTH_CLEANUP(T,f) "),                                    "one should be as no GNU C has it ... failed !");     -- As nothing,
      assert (has ("#define OTH_DECLARE(T,t) T *t ##_new (void); OTH_ALIAS (T)"),   "one after a name should be ... failed !");
      assert (has ("#define OTH_ALIAS(T) typedef T T ##_alias;"),                   "one which its body names should be ... failed !");
      assert (has ("#define OTH_EXPORT(type) extern type"),                         "one ahead of a declaration should be ... failed !");
      assert (has ("#define OTH_BEGIN"),                                            "and one ahead of one after a name ... failed !");     -- As an odd name.
      assert (has ("#define OTH_ASSERT(e) typedef char oth_assert [(e) ? 1 : -1];"),
              "one which a call of their own expands to should be ... failed !");
      assert (Index (Text, "OTH_EACH") = 0,                                         "nor one which the header tests ... failed !");
      assert (Index (Text, "OTH_UNUSED") = 0,                                       "one which nothing uses should not ... failed !");
      assert (Index (Text, "define thing_count") = 0,                               "a function after one should not ... failed !");
      assert (Index (Text, "define OWN_") = 0,                                      "one which the header defines should not ... failed !");
      assert (Index (Text, "OTH_HIDDEN") = 0,                                       "nor one which swig4ada does not see ... failed !");
      assert (Comment < Index (Text, "%include ""use.h"""),                         "they should be ahead of the headers ... failed !");
      assert (Index (Plain, "which is not GNU C") = 0,                              "none should be where none is used ... failed !");
   end Called_Test;



   procedure Attribute_Test
   --
   -- A macro of another library which a header has between the name of an alias and its '=',
   -- where only an attribute may be, is defined as nothing, with any arguments, as swig4ada
   -- reads it as a name: thrust's 'using first_argument_type _CCCL_ALIAS_ATTRIBUTE
   -- (CCCL_DEPRECATED) = T;', of libcudacxx.
   --
   is
      Text  : unbounded_String;
      Plain : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

   begin
      make ("at/use.hpp",     "#define OWN_ATTR"                                         & LF
                            & "struct S"                                                 & LF
                            & "{"                                                        & LF
                            & "   using first OTH_ALIAS_ATTR (OTH_DEPRECATED) = int;"    & LF
                            & "   using second OWN_ATTR = int;"                          & LF
                            & "};"                                                       & LF
                            & "using third OTH_PLAIN = S;"                               & LF
                            & "#ifdef _MSC_VER"                                          & LF
                            & "using fourth OTH_MS = S;"                                 & LF
                            & "#endif"                                                   & LF);
      make ("at/plain.hpp",   "using fifth = int;" & LF);

      Text  := to_Draft ([full ("at/use.hpp")])  .Text;
      Plain := to_Draft ([full ("at/plain.hpp")]).Text;

      assert (has ("#define OTH_ALIAS_ATTR(...)"),                 "one with arguments should be defined as nothing ... failed !");
      assert (has ("#define OTH_PLAIN"),                           "and one without ... failed !");
      assert (Index (Text, "define OWN_ATTR") = 0,                 "but not one which the header defines ... failed !");
      assert (Index (Text, "OTH_MS") = 0,                          "nor one which swig4ada does not see ... failed !");
      assert (Index (Text, "#define OTH_PLAIN") < Index (Text, "%include ""use.hpp"""),
              "they should be ahead of the headers ... failed !");
      assert (Index (Plain, "only an attribute") = 0,              "none should be where there is none ... failed !");
   end Attribute_Test;



   procedure Foreign_Test
   --
   -- A macro of another library which the body of a macro of the headers names, where their code
   -- expands that, is defined ahead of the headers as gcc defines it, with those which its body
   -- names or pastes together, as swig4ada reads no header of another library: thrust's
   -- THRUST_NAMESPACE_BEGIN names libcudacxx's _CCCL_PP_SPLICE_WITH. So too where another
   -- header expands the macro. Not where nothing expands it, nor one which is only within the
   -- body of a function, which swig4ada passes over, nor one which the headers test, nor one of
   -- the C library.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Text  : unbounded_String;
      Plain : unbounded_String;

      function has (Name : in String) return Boolean
      is (Index (Text, LF & "#define " & Name) /= 0);

   begin
      make ("fr_pc/s4g_frn.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_frn" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                & "Cflags: -I${prefix}/fr_frn");
      make ("fr_frn/s4g_frn.h",   "#include <stddef.h>"                                        & LF     -- Another library,
                                & "#define FRN_EXPORT extern"                                  & LF     -- whose odd name has gcc asked.
                                & "#define FRN_SPLICE_DISPATCH(N) FRN_SPLICE_IMPL##N"          & LF
                                & "#define FRN_SPLICE_IMPL1(a) a"                              & LF
                                & "#define FRN_SPLICE_IMPL2(a, b) a##_##b"                     & LF
                                & "#define FRN_SPLICE(a, b) FRN_SPLICE_DISPATCH (2) (a, b)"    & LF
                                & "#define FRN_LOG(x) frn_log (x)"                             & LF
                                & "#define FRN_TESTED 1"                                       & LF
                                & "#define FRN_OPEN(n) extern"                                 & LF
                                & "#define FRN_CAST(x) ((int) (x))"                            & LF
                                & "#define FRN_UNUSED 1");
      make ("fr/ns.h",            "#include <s4g_frn.h>"                                       & LF     -- Of the library too,
                                & "#define NS_BEGIN FRN_OPEN (ns)"                             & LF     -- whose macro use.h expands,
                                & "#define NS_CAST(x) FRN_CAST (x)"                            & LF     -- and one which nothing does.
                                & "int ns (void);");
      make ("fr/use.h",           "#include <s4g_frn.h>"                                       & LF
                                & "#include ""ns.h"""                                          & LF
                                & "NS_BEGIN int use_begun (void);"                             & LF
                                & "#define USE_NAME FRN_SPLICE (use, v1)"                      & LF
                                & "#define USE_NONE NULL"                                      & LF
                                & "FRN_EXPORT int USE_NAME (void);"                            & LF
                                & "FRN_EXPORT void *use_none (void *p);"                       & LF
                                & "static inline int use_log (void) { return FRN_LOG (1); }"   & LF
                                & "static void *const use_null = USE_NONE;"                    & LF
                                & "#ifdef FRN_TESTED"                                          & LF
                                & "int use_tested (void);"                                     & LF
                                & "#endif");
      make ("fr/plain.h",         "#include <s4g_frn.h>" & LF & "#define PLAIN_NAME FRN_SPLICE (plain, v1)" & LF & "int plain (void);");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("fr_pc"));
      Text  := to_Draft ([full ("fr/use.h")])  .Text;
      Plain := to_Draft ([full ("fr/plain.h")]).Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (Index (Text, "// So are these of other libraries, which the headers' macros name") /= 0,
              "the draft should tell why it defines them ... failed !");
      assert (has ("FRN_SPLICE(a,b) "),             "one which a macro's body names should be defined ... failed !");
      assert (has ("FRN_SPLICE_DISPATCH(N) "),      "so should one which its body names ... failed !");
      assert (has ("FRN_SPLICE_IMPL1(a) "),         "and each which that pastes together ... failed !");
      assert (has ("FRN_SPLICE_IMPL2(a,b) "),       "and each which that pastes together ... failed !");
      assert (has ("FRN_OPEN(n) "),                 "one which another header's macro names should be ... failed !");
      assert (not has ("FRN_CAST"),                 "but not where nothing expands that macro ... failed !");
      assert (not has ("FRN_LOG"),                  "one within the body of a function should not ... failed !");
      assert (not has ("FRN_TESTED"),               "nor one which the headers test ... failed !");
      assert (not has ("FRN_UNUSED"),               "nor one which nothing names ... failed !");
      assert (not has ("NULL"),                     "nor one of the C library ... failed !");
      assert (Index (Text, "#define FRN_SPLICE(") < Index (Text, "%include ""use.h"""),
              "they should be ahead of the headers ... failed !");
      assert (Index (Plain, "FRN_SPLICE") = 0,      "none should be where gcc is not asked ... failed !");
   end Foreign_Test;



   procedure Borrowed_Test
   --
   -- A macro which the headers define, but only after they undefine it, and which their code
   -- uses ahead of that, as tk.h's EXTERN names tcl.h's TCL_STORAGE_CLASS, which it undefines
   -- and defines again at its end, is defined ahead of the headers as gcc defines it, with those
   -- which its body names; but not where a header defines it and does not undefine it, as
   -- swig4ada would stop at the redefinition, nor where a header tests it, as an X-macro which
   -- the includer of a header is to define, as LLVM's OMPKinds.def does OMP_REQUIRES_TRAIT, nor
   -- one with parameters, as tclDecls.h declares Tcl_EvalObj, which tcl.h then undefines and
   -- defines as a macro.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Text   : unbounded_String;
      Bare   : unbounded_String;
      Tested : unbounded_String;
   begin
      make ("bw_pc/s4g_bwo.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_bwo" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                & "Cflags: -I${prefix}/bw_oth");
      make ("bw_oth/s4g_bwo.h",   "#define BWO_IMPORT"                     & LF     -- Another library.
                                & "#define BWO_STORAGE BWO_IMPORT"         & LF
                                & "#define bwo_call(x) bwo_call_2 (x, 0)");
      make ("bw/use.h",           "#include <s4g_bwo.h>"                   & LF
                                & "#define USE_EXTERN extern BWO_STORAGE"  & LF
                                & "USE_EXTERN int use (void);"             & LF
                                & "USE_EXTERN int bwo_call (int x);"       & LF
                                & "#undef BWO_STORAGE"                     & LF
                                & "#undef bwo_call"                        & LF
                                & "#define BWO_STORAGE BWO_IMPORT");
      make ("bw/bare.h",          "#include <s4g_bwo.h>"                   & LF
                                & "#define BARE_EXTERN extern BWO_STORAGE" & LF
                                & "BARE_EXTERN int bare (void);"           & LF
                                & "#undef BWO_STORAGE"                     & LF
                                & "#include ""again.h""");
      make ("bw/again.h",         "#define BWO_STORAGE BWO_IMPORT"         & LF     -- Without undefining it.
                                & "int again (void);");
      make ("bw/tested.h",        "#include <s4g_bwo.h>"                   & LF
                                & "#ifdef BWO_STORAGE"                     & LF
                                & "#define TEST_EXTERN extern BWO_STORAGE" & LF
                                & "#endif"                                 & LF
                                & "TEST_EXTERN int tested (void);"         & LF
                                & "#undef BWO_STORAGE");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("bw_pc"));
      Text   := to_Draft ([full ("bw/use.h")])   .Text;
      Bare   := to_Draft ([full ("bw/bare.h")])  .Text;
      Tested := to_Draft ([full ("bw/tested.h")]).Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (Index (Text, "which the headers' code uses ahead of their own") /= 0,
              "the draft should tell why it defines them ... failed !");
      assert (Index (Text, LF & "%define BWO_STORAGE BWO_IMPORT %enddef" & LF) /= 0,
              "one which the code uses ahead of its own definition should be defined ... failed !");
      assert (Index (Text, LF & "#define BWO_IMPORT" & LF) /= 0,
              "so should one which its body names ... failed !");
      assert (Index (Text, "bwo_call") = 0,
              "but not one with parameters ... failed !");
      assert (Index (Text, "%define BWO_STORAGE") < Index (Text, "%include ""use.h"""),
              "they should be ahead of the headers ... failed !");
      assert (Index (Bare, "define BWO_STORAGE") = 0,
              "but not where a header defines it and does not undefine it ... failed !");
      assert (Index (Tested, "define BWO_STORAGE") = 0,
              "nor where a header tests it ... failed !");
   end Borrowed_Test;



   procedure Repeated_Test
   --
   -- A macro of another library which the headers call where a declaration begins is defined
   -- with those which its body names or pastes together, those of a table which a number
   -- indexes, and those which a word that it passes to a macro which pastes begins, as boost's
   -- 'BOOST_PP_CAT (BOOST_PP_REPEAT_CHECK_, ...)': 2geom's multi-index.h calls boost's
   -- BOOST_PP_REPEAT_FROM_TO, which is such a call, so it is defined by '#define', as swig4ada
   -- does not read a '%define' whose body comes to the name of a macro with parameters with the
   -- arguments after it. And where the bodies of their own macros which their code so expands
   -- name another library's, those are defined too (multi-index.h's BOOST_PP_ENUM_PARAMS).
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Rep   : unbounded_String;
      Times : unbounded_String;
   begin
      make ("rp_pc/s4g_rpo.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_rpo" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                & "Cflags: -I${prefix}/rp_oth");
      make ("rp_oth/s4g_rpo.h",   "#define RPO_REPEAT(m) m (1) m (2)"            & LF     -- Another library.
                                & "#define RPO_PARAMS(n) int p##n __attribute__ ((unused))" & LF
                                & "#define RPO_CAT(a,b) RPO_CAT_I(a, b)"         & LF
                                & "#define RPO_CAT_I(a,b) a ## b"                & LF
                                & "#define RPO_TIMES RPO_CAT (RPO_TIMES_, 1)"    & LF
                                & "#define RPO_TIMES_1(m) m (3)"                 & LF
                                & "#define RPO_TIMES_2(m) m (4)"                 & LF
                                & "#ifndef __GNUC__"                             & LF     -- As glibc's sys/cdefs.h,
                                & "#define __attribute__(xyz)"                   & LF
                                & "#endif");
      make ("rp/rep.h",           "#include <s4g_rpo.h>"                          & LF
                                & "#define REP_MAKE(n) int rep (RPO_PARAMS (n)) __attribute__ ((pure));" & LF
                                & "int x;"                                       & LF
                                & "RPO_REPEAT (REP_MAKE)");
      make ("rp/times.h",         "#include <s4g_rpo.h>"                          & LF
                                & "#define TIMES_MAKE(n) int times##n (void);"    & LF
                                & "int y;"                                       & LF
                                & "RPO_TIMES (TIMES_MAKE)");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("rp_pc"));
      Rep   := to_Draft ([full ("rp/rep.h")])  .Text;
      Times := to_Draft ([full ("rp/times.h")]).Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (Index (Rep, LF & "#define RPO_REPEAT(m) m (1) m (2)" & LF) /= 0,
              "the macro which the header calls should be defined ... failed !");
      assert (Index (Rep, LF & "#define RPO_PARAMS(n) int p ##n __attribute__ ((unused))" & LF) /= 0,     -- As gcc writes it.
              "so should one which the body of its own macro, which it passes, names ... failed !");
      assert (Index (Rep, "define __attribute__") = 0,
              "but not a keyword ... failed !");
      assert (Index (Times, LF & "#define RPO_TIMES RPO_CAT (RPO_TIMES_, 1)" & LF) /= 0,
              "a call which pastes should be defined by '#define' ... failed !");
      assert (         Index (Times, LF & "#define RPO_TIMES_1(m) m (3)" & LF) /= 0
              and then Index (Times, LF & "#define RPO_TIMES_2(m) m (4)" & LF) /= 0
              and then Index (Times, LF & "#define RPO_CAT_I(a,b) a ## b" & LF) /= 0,
              "so should those which it pastes together ... failed !");
   end Repeated_Test;



   procedure Features_Test
   --
   -- A macro of the features of the C library which a header that the draft follows defines
   -- surely, as php's php_config.h does _GNU_SOURCE, is given in the options, as the wrapper
   -- includes the C library's headers ahead of the library's, and glibc reads it only ahead of
   -- its first: but only those which add declarations, and not in C++, as g++ defines
   -- _GNU_SOURCE itself.
   --
   is
      the_Draft : swig4ada_GUI.Draft.Item;

      function has (Option : in String) return Boolean
      is (Index (" " & the_Draft.Options & " ", " " & Option & " ") /= 0);

   begin
      make ("ft/conf.h",   "#ifndef _GNU_SOURCE"            & LF     -- Within an '#ifndef' of itself,
                         & "# define _GNU_SOURCE 1"         & LF
                         & "#endif"                         & LF
                         & "#define _LARGEFILE64_SOURCE"    & LF     -- of no body,
                         & "#ifdef CONF_BSD"                & LF
                         & "#define _DEFAULT_SOURCE"        & LF     -- not where it is doubtful,
                         & "#endif"                         & LF
                         & "#define _XOPEN_SOURCE 700");             -- nor one which hides declarations.
      make ("ft/use.h",    "#include ""conf.h""" & LF & "int f (int);");
      make ("ft/cls.h",    "#include ""conf.h""" & LF & "class C { public: int f (); };");

      the_Draft := to_Draft ([full ("ft/use.h")]);
      assert (has ("-D_GNU_SOURCE=1"),                "_GNU_SOURCE should be given with its body ... failed !");
      assert (has ("-D_LARGEFILE64_SOURCE="),         "_LARGEFILE64_SOURCE should be given, of no body ... failed !");
      assert (Index (the_Draft.Options, "_DEFAULT_SOURCE") = 0,   "a doubtful one should not be ... failed !");
      assert (Index (the_Draft.Options, "_XOPEN_SOURCE")   = 0,   "nor one which hides declarations ... failed !");
      assert (Index (the_Draft.Text, "// swig4ada and the compiler of the wrapper are given -D_GNU_SOURCE=1 (conf.h)") /= 0,
              "the draft should tell why ... failed !");

      the_Draft := to_Draft ([full ("ft/cls.h")]);
      assert (Index (the_Draft.Options, "_GNU_SOURCE") = 0,   "none should be given in C++ ... failed !");
   end Features_Test;



   procedure Namespace_Test
   --
   -- A macro of another library which opens a namespace, or closes it, is defined ahead of the
   -- headers as gcc defines it, with the macros which name the namespace, as swig4ada reads no
   -- header of another library: libcudacxx's _LIBCUDACXX_BEGIN_NAMESPACE_STD, 'namespace cuda {
   -- namespace std { inline namespace _LIBCUDACXX_ABI_NAMESPACE {'; and those which their bodies
   -- paste together, as of thrust's 'inline namespace _CCCL_PP_SPLICE_WITH (...) {'.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Text : unbounded_String;

      function has (Name : in String) return Boolean
      is (Index (Text, LF & "#define " & Name) /= 0 or else Index (Text, LF & "%define " & Name) /= 0);

   begin
      make ("ns_pc/s4g_nsp.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_nsp" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                & "Cflags: -I${prefix}/ns_nsp");
      make ("ns_nsp/s4g_nsp.h",   "#define NSP_EXPORT extern"                                   & LF     -- Another library, whose odd name
                                & "#define NSP_CAT1(a, b) a##b"                                 & LF     -- has gcc asked.
                                & "#define NSP_CAT(a, b) NSP_CAT1 (a, b)"                       & LF
                                & "#define NSP_ABI NSP_CAT (v, 2)"                              & LF
                                & "#define NSP_BEGIN namespace nsp { inline namespace NSP_ABI {" & LF
                                & "#define NSP_END } }"                                         & LF
                                & "#define NSP_ALIAS namespace fs = nsp;"                       & LF
                                & "#define NSP_PICK(N) NSP_PICK_##N"                            & LF     -- A name pasted together, as
                                & "#define NSP_PICK_1(a) a"                                     & LF     -- libcudacxx's _CCCL_PP_SPLICE_WITH
                                & "#define NSP_PICK_2(a, b) a##_##b"                            & LF     -- of thrust's and cub's namespaces.
                                & "#define NSP_INNER NSP_PICK (2) (in, 2)"                      & LF
                                & "#define NSP_BEGIN2 namespace nsp2 { inline namespace NSP_INNER {" & LF
                                & "#define NSP_END2 } }");
      make ("ns/use.h",           "#include <s4g_nsp.h>"                                        & LF
                                & "NSP_EXPORT int f (void);"                                    & LF
                                & "NSP_BEGIN"                                                   & LF
                                & "class C { public: int g (); };"                              & LF
                                & "NSP_END"                                                     & LF
                                & "NSP_BEGIN2"                                                  & LF
                                & "class D { public: int h (); };"                              & LF
                                & "NSP_END2"                                                    & LF
                                & "NSP_ALIAS");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("ns_pc"));
      Text := to_Draft ([full ("ns/use.h")]).Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (Index (Text, LF & "%define NSP_BEGIN namespace nsp { inline namespace NSP_ABI { %enddef" & LF) /= 0,
              "the macro which opens the namespace should be defined ... failed !");
      assert (Index (Text, LF & "%define NSP_END } } %enddef" & LF) /= 0,
              "and that which closes it ... failed !");
      assert (Index (Text, "// So are these, which they name, as the name of a namespace") /= 0,
              "the draft should tell why it defines its name's ... failed !");
      assert (has ("NSP_ABI "),                   "the macro of its name should be defined ... failed !");
      assert (has ("NSP_CAT(a,b) "),              "and those which its body names ... failed !");
      assert (has ("NSP_CAT1(a,b) "),             "and so on ... failed !");
      assert (not has ("NSP_ALIAS"),              "a namespace's alias should not be ... failed !");
      assert (has ("NSP_INNER "),                 "the macro of another's name should be defined ... failed !");
      assert (has ("NSP_PICK(N) "),               "and that which its body names ... failed !");
      assert (has ("NSP_PICK_1(a) "),             "and each which that pastes together ... failed !");
      assert (has ("NSP_PICK_2(a,b) "),           "and each which that pastes together ... failed !");
      assert (Index (Text, "NSP_BEGIN namespace") < Index (Text, "%include ""use.h"""),
              "they should be ahead of the headers ... failed !");
   end Namespace_Test;



   procedure odd_Definition_Test
   --
   -- Of the names which a header has where only a macro may be, one which another library
   -- defines as a whole declaration is defined ahead of the headers as gcc defines it, as
   -- Python's 'PyObject_HEAD', which pybind11's common.h has ahead of the other members of a
   -- structure, and one which the header defines only where swig4ada does not see it, as for
   -- compilers which it is not, is defined as nothing, as pybind11's PYBIND11_WARNING_PUSH, or
   -- with any arguments where the header calls it, as mad.h's MAD_DEPRECATED_MSG; but not one
   -- which a header tests.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Text : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

   begin
      make ("wh_pc/s4g_whole.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_whole" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                  & "Cflags: -I${prefix}/wh_oth");
      make ("wh_oth/s4g_whole.h",   "typedef struct obj { long refs; } obj;"    & LF     -- Another library.
                                  & "#define OBJ_HEAD obj ob_base;"             & LF
                                  & "#define OBJ_TYPE obj");
      make ("wh/use.h",             "#include <s4g_whole.h>"                                & LF
                                  & "#ifdef __cplusplus"                                    & LF     -- Which swig4ada does not see
                                  & "extern ""C"" {"                                        & LF     -- of a header of C.
                                  & "#endif"                                                & LF
                                  & "#ifdef _MSC_VER"                                       & LF
                                  & "#   define USE_DEPR(m) __declspec (deprecated (m))"    & LF
                                  & "#   define USE_SIZE long"                              & LF
                                  & "#endif"                                                & LF
                                  & "USE_DEPR (""old"")"                                    & LF
                                  & "extern int old_count;"                                 & LF
                                  & "typedef USE_SIZE (use_fn) (int);"                      & LF
                                  & "#if defined (USE_STATIC) && !defined (USE_STATIC_ON)"  & LF
                                  & "#   define USE_STATIC_ON"                              & LF
                                  & "#   define USE_LIST(X) X (one) X (two)"                & LF
                                  & "typedef enum { USE_LIST (USE_ITEM) } use_list;"        & LF
                                  & "#endif"                                                & LF
                                  & "#if defined (_MSC_VER)"                                & LF
                                  & "#   define USE_PUSH __pragma (warning (push))"         & LF
                                  & "#elif defined (__GNUC__)"                              & LF
                                  & "#   define USE_PUSH _Pragma (""GCC diagnostic push"")" & LF
                                  & "#endif"                                                & LF
                                  & "#ifdef _MSC_VER"                                       & LF
                                  & "#   define USE_SEEN __declspec (dllexport)"            & LF
                                  & "#else"                                                 & LF
                                  & "#   define USE_SEEN"                                   & LF
                                  & "#endif"                                                & LF
                                  & "USE_PUSH"                                              & LF
                                  & "struct instance {"                                     & LF
                                  & "   OBJ_HEAD"                                           & LF
                                  & "   union { void *p; long l; } u;"                      & LF
                                  & "};"                                                    & LF
                                  & "USE_SEEN struct other { int o; };"                     & LF
                                  & "#ifdef _MSC_VER"                                       & LF
                                  & "#   define USE_INLINE __inline"                        & LF
                                  & "#endif"                                                & LF
                                  & "#ifdef USE_INLINE"                                     & LF
                                  & "USE_INLINE int twice (int x) { return 2 * x; }"        & LF
                                  & "#endif"                                                & LF
                                  & "USE_INLINE struct third { int t; };"                   & LF
                                  & "OBJ_TYPE *make (void);"                                & LF
                                  & "#ifdef __cplusplus"                                    & LF
                                  & "}"                                                     & LF
                                  & "#endif");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("wh_pc"));
      Text := to_Draft ([full ("wh/use.h")]).Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (has ("#define USE_PUSH"),                       "one which swig4ada does not see defined should be nothing ... failed !");
      assert (Index (Text, "define USE_SEEN") = 0,            "one which it sees defined should not be ... failed !");
      assert (Index (Text, "define USE_INLINE") = 0,          "nor one which a header tests ... failed !");
      assert (has ("#define USE_DEPR(...)"),                  "one called should be nothing, with any arguments ... failed !");
      assert (Index (Text, "define USE_SIZE") = 0,            "but not one called which it defines without parameters ... failed !");
      assert (Index (Text, "define USE_LIST") = 0,            "nor one which swig4ada does not see used ... failed !");
      assert (has ("%define OBJ_HEAD obj ob_base; %enddef"),  "a whole declaration should be as gcc defines it ... failed !");
      assert (Index (Text, "define OBJ_TYPE") = 0,            "but not one which is no declaration ... failed !");
      assert (Index (Text, "#define USE_PUSH") < Index (Text, "%include ""use.h"""),   "they should be ahead of the headers ... failed !");
   end odd_Definition_Test;



   procedure class_Macro_Test
   --
   -- The macros which another library's headers use within a class where only a macro may be,
   -- as Qt's: Q_OBJECT, alone on its line ahead of 'public:' or 'Q_PROPERTY (...)', which gcc
   -- defines as the declarations of the members of the meta-object of its class, and ends with
   -- macros which are but pragmas and attributes; Q_GADGET, which is but a call of another
   -- such; and 'public Q_SLOTS:' and 'Q_SIGNALS:', between an access specifier and its ':', or
   -- alone ahead of a ':', which it defines as nothing and as 'public'.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Text : unbounded_String;

      function has (Part : in String) return Boolean
      is (Index (Text, Part) /= 0);

   begin
      make ("cm_pc/s4g_cm.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_cm" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                               & "Cflags: -I${prefix}/cm_oth");
      make ("cm_oth/s4g_cm.h",   "#define S4G_PUSH _Pragma (""GCC diagnostic push"")"                          & LF     -- Another library.
                               & "#define S4G_POP _Pragma (""GCC diagnostic pop"")"                            & LF
                               & "#define S4G_ANNOTATE(...)"                                                  & LF
                               & "#define S4G_COMMON static void meta_call (int);"                            & LF
                               & "#define S4G_OBJECT public: S4G_PUSH static const int meta; virtual const int *meta_of () const;"
                               &                   " private: S4G_COMMON S4G_POP S4G_ANNOTATE (qobject, """")" & LF
                               & "#define S4G_GADGET_EXPORT(...) public: static __VA_ARGS__ const int meta; private: S4G_COMMON"
                               &                               " S4G_ANNOTATE (gadget, """")"                  & LF
                               & "#define S4G_GADGET S4G_GADGET_EXPORT ()"                                    & LF
                               & "#define S4G_SIGNALS public S4G_ANNOTATE (signal)"                           & LF
                               & "#define S4G_SLOTS S4G_ANNOTATE (slot)"                                      & LF
                               & "#define S4G_PROPERTY(...) S4G_ANNOTATE (property, __VA_ARGS__)");
      make ("cm/thing.hpp",      "#include <s4g_cm.h>"                    & LF
                               & "class Thing"                            & LF
                               & "{"                                      & LF
                               & "    S4G_OBJECT"                         & LF
                               & "    S4G_PROPERTY (int size READ size)"  & LF
                               & "public:"                                & LF
                               & "    int size () const;"                 & LF
                               & "public S4G_SLOTS:"                      & LF
                               & "    void run ();"                       & LF
                               & "S4G_SIGNALS:"                           & LF
                               & "    void done ();"                      & LF
                               & "};"                                     & LF
                               & "class Plain"                            & LF
                               & "{"                                      & LF
                               & "    S4G_GADGET"                         & LF
                               & ""                                       & LF
                               & "public:"                                & LF
                               & "    int p;"                             & LF
                               & "};");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("cm_pc"));
      Text := to_Draft ([full ("cm/thing.hpp")]).Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (has ("define S4G_OBJECT public: S4G_PUSH static const int meta;"),   "Q_OBJECT should be as gcc defines it ... failed !");
      assert (has ("define S4G_GADGET S4G_GADGET_EXPORT ()"),                      "and Q_GADGET ... failed !");
      assert (has ("define S4G_GADGET_EXPORT(...) public:"),                       "with the macros which they name ... failed !");
      assert (has ("define S4G_COMMON static void meta_call (int);"),              "of their whole bodies ... failed !");
      assert (has ("%define S4G_SIGNALS public %enddef"),                          "Q_SIGNALS should be 'public' ... failed !");
      assert (has ("#define S4G_SLOTS" & LF),                                      "and Q_SLOTS nothing ... failed !");
      assert (has ("define S4G_PROPERTY(...)"),                                    "and Q_PROPERTY as gcc defines it ... failed !");
      assert (Index (Text, "S4G_OBJECT") < Index (Text, "%include ""thing.hpp"""),  "they should be ahead of the headers ... failed !");
   end class_Macro_Test;



   procedure Clearing_Test
   --
   -- A macro of another library which the parts around an '#error' of a header test, which
   -- swig4ada is sure to see as it reads none of that library, is defined ahead of the headers
   -- as gcc defines it, where it clears the '#error': GLib's 'GLIB_SIZEOF_VOID_P', by which
   -- GStreamer's gstidstr.h lays out 'GstIdStr'.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Text  : unbounded_String;
      Plain : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

      function Comment return Natural
      is (Index (Text, "// swig4ada reads no header of another library, so the headers would stop it at an #error without"));

   begin
      make ("cr_pc/s4g_cro.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_cro" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                & "Cflags: -I${prefix}/cr_oth");
      make ("cr_oth/s4g_cro.h",   "#define CRO_SIZEOF_P CRO_EIGHT"           & LF     -- Another library,
                                & "#define CRO_EIGHT (8 + 0 * __GNUC__)"   & LF     -- whose body names another, and gcc's own,
                                & "#define CRO_FLAG 1"                     & LF
                                & "#define CRO_UNTESTED 1");
      make ("cr/use.h",           "#include <s4g_cro.h>"                         & LF
                                & "#define OWN_SIZE 0"                           & LF
                                & "typedef struct"                               & LF
                                & "{"                                            & LF
                                & "   void *p;"                                  & LF
                                & "#if CRO_SIZEOF_P == 8"                        & LF     -- An '#error' which it clears,
                                & "   char pad[8];"                              & LF
                                & "#elif CRO_SIZEOF_P == 4"                      & LF
                                & "   char pad[12];"                             & LF
                                & "#else"                                        & LF
                                & "#error ""Only 32 or 64 bit pointers."""       & LF
                                & "#endif"                                       & LF
                                & "} Id;"                                        & LF
                                & "#ifndef __GNUC__"                             & LF     -- but not one which gcc's own
                                & "#error ""Not gcc."""                          & LF     -- clears,
                                & "#endif"                                       & LF
                                & "#ifdef SWIG"                                  & LF     -- nor swig4ada's,
                                & "#error ""Not SWIG."""                         & LF
                                & "#endif"                                       & LF
                                & "#if OWN_SIZE == 0 && !defined (_MSC_VER)"     & LF     -- nor one of the header's own,
                                & "#error ""Own."""                              & LF     -- or which gcc does not define,
                                & "#endif"                                       & LF
                                & "#if CRO_UNTESTED"                             & LF     -- nor one around no '#error'.
                                & "int untested;"                                & LF
                                & "#endif"                                       & LF
                                & "int use (Id *id);");
      make ("cr/plain.h",         "#include <s4g_cro.h>"   & LF
                                & "#ifdef CRO_FLAG"        & LF     -- Where swig4ada sees no '#error', as gcc would
                                & "#error ""Flagged."""    & LF     -- show this one.
                                & "#endif"                 & LF
                                & "int plain (void);");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("cr_pc"));
      Text  := to_Draft ([full ("cr/use.h")])  .Text;
      Plain := to_Draft ([full ("cr/plain.h")]).Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (Comment /= 0,                                             "the draft should tell why it defines them ... failed !");
      assert (has ("%define CRO_SIZEOF_P CRO_EIGHT %enddef"),           "one which clears the '#error' should be ... failed !");
      assert (has ("%define CRO_EIGHT (8 + 0 * __GNUC__) %enddef"),     "one which its body names should be ... failed !");
      assert (Index (Text, "define __GNUC__") = 0,                      "but not gcc's own ... failed !");
      assert (Index (Text, "define SWIG")     = 0,                      "swig4ada's own should not be ... failed !");
      assert (Index (Text, "OWN_SIZE ")       = 0,                      "the header's own should not be ... failed !");
      assert (Index (Text, "CRO_UNTESTED")    = 0,                      "one around no '#error' should not be ... failed !");
      assert (Comment < Index (Text, "%include ""use.h"""),             "they should be ahead of the headers ... failed !");
      assert (Index (Plain, "CRO_") = 0,                                "none should be where swig4ada sees no '#error' ... failed !");
   end Clearing_Test;



   procedure Ahead_Test
   --
   -- An include within a part on the value of a macro which the draft defines ahead of the
   -- headers as gcc defines it, as one which clears an '#error', is followed where the macro
   -- makes it likely, as swig4ada reads the part: thrust's async/copy.h includes
   -- detail/type_deduction.h, of its THRUST_RETURNS, within '#if _CCCL_STD_VER >= 2014', of
   -- libcudacxx's, which cpp14_required.h is an '#error' without.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Text : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line) /= 0);

   begin
      make ("ah_pc/s4g_aho.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_aho" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                & "Cflags: -I${prefix}/ah_oth");
      make ("ah_oth/s4g_aho.h",   "#define AHO_STD 2020");     -- Another library.
      make ("ah/req.h",           "#include <s4g_aho.h>"         & LF
                                & "#if AHO_STD < 2014"           & LF     -- An '#error' which it clears,
                                & "#error ""C++14 is needed."""  & LF
                                & "#endif");
      make ("ah/deduce.h",        "#define DEDUCED(x) x");
      make ("ah/later.h",         "int later (void);");
      make ("ah/top.h",           "#include ""req.h"""           & LF
                                & "#if AHO_STD >= 2014"          & LF     -- whose value makes an include likely,
                                & "#include ""deduce.h"""        & LF
                                & "#endif"                       & LF
                                & "#if AHO_STD >= 2030"          & LF     -- but not this one.
                                & "#include ""later.h"""         & LF
                                & "#endif"                       & LF
                                & "int DEDUCED (top) (void);");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("ah_pc"));
      Text := to_Draft ([full ("ah/top.h")]).Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (has ("%define AHO_STD 2020 %enddef"),                              "the macro should be defined ahead ... failed !");
      assert (has ("%import  ""deduce.h""") or else has ("%include ""deduce.h"""),   "the include which it makes likely should be followed ... failed !");
      assert (not has ("// %include ""deduce.h"""),                              "and not left as doubtful ... failed !");
      assert (Index (Text, """deduce.h""") < Index (Text, "%include ""top.h"""),   "but ordered ahead of its includer ... failed !");
      assert (has ("// %include ""later.h"""),                                  "but not one which it does not ... failed !");
   end Ahead_Test;



   procedure Members_Test
   --
   -- A macro of another library which the conditions of the parts within the braces of a
   -- structure test, which swig4ada does not read, is defined ahead of the headers as gcc
   -- defines it: glibc's '__BYTE_ORDER', by which ieee754.h lays out its bit fields; where gcc
   -- is asked of the other library's macros for more, or where such a condition compares two of
   -- them with each other, as alsa's ump_msg.h does '__BYTE_ORDER == __BIG_ENDIAN', or where the
   -- header of the other library which a header includes defines one, as tcl.h does the
   -- TCL_MAJOR_VERSION of itclInt.h's ItclClassCmdInfo; and one which the body of such a macro
   -- of the headers names, as syslog-ng's STATS_COUNTER_MAX_VALUE does GLib's G_MAXSIZE.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Text      : unbounded_String;
      Plain     : unbounded_String;
      Elsewhere : unbounded_String;
      Compared  : unbounded_String;
      Reached   : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

      function Comment return Natural
      is (Index (Text, "// swig4ada reads no header of another library, so these, which the headers test within the braces"));

   begin
      make ("mb_pc/s4g_mbo.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_mbo" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                & "Cflags: -I${prefix}/mb_oth");
      make ("mb_oth/s4g_mbo.h",   "#define MBO_ORDER MBO_LITTLE"   & LF     -- Another library,
                                & "#define MBO_LITTLE 1234"        & LF     -- whose body names another,
                                & "#define MBO_BIG 4321"           & LF
                                & "#define MBO_CALL(x) x"          & LF
                                & "#define MBO_VIA MBO_CALL (1)"   & LF
                                & "#define __cpp_lib_mbo 1"        & LF
                                & "#define MBO_OUTSIDE 1"          & LF
                                & "#define MBO_SIZE 64"            & LF
                                & "#define MBO_API");
      make ("mb/use.h",           "#include <s4g_mbo.h>"                       & LF
                                & "#define OWN_FLAG 1"                         & LF
                                & "#define OWN_MAX OWN_INNER"                  & LF
                                & "#define OWN_INNER MBO_SIZE"                 & LF
                                & "struct bits"                                & LF
                                & "{"                                          & LF
                                & "#if MBO_ORDER == MBO_BIG"                   & LF     -- Which a structure's members test,
                                & "   unsigned hi : 4;"                        & LF
                                & "   unsigned lo : 4;"                        & LF
                                & "#else"                                      & LF
                                & "   unsigned lo : 4;"                        & LF
                                & "   unsigned hi : 4;"                        & LF
                                & "#endif"                                     & LF
                                & "#if MBO_VIA && OWN_FLAG && __GNUC__"        & LF     -- but not one whose body names a macro with parameters,
                                & "   int via;"                                & LF     -- nor the header's own, nor gcc's own,
                                & "#endif"                                     & LF
                                & "#if OWN_MAX < 99"                           & LF     -- Of the header's own, those which the body names,
                                & "   int own;"                                & LF     -- and theirs,
                                & "#endif"                                     & LF
                                & "#if __cpp_lib_mbo"                          & LF     -- nor one of the features of the C++ library,
                                & "   int lib;"                                & LF
                                & "#endif"                                     & LF
                                & "};"                                         & LF
                                & "#if MBO_OUTSIDE"                            & LF     -- nor one outside a structure.
                                & "int outside;"                               & LF
                                & "#endif"                                     & LF
                                & "MBO_API int use (struct bits *b);");        -- An odd name, for which gcc is asked.
      make ("mb/plain.h",         "#include <s4g_mbo.h>"                       & LF
                                & "struct bits"                                & LF
                                & "{"                                          & LF
                                & "#if MBO_ORDER == 1234"                      & LF     -- Where gcc is not asked for more, it is asked
                                & "   unsigned hi : 4;"                        & LF     -- for these where the header of the other library
                                & "#endif"                                     & LF     -- defines one,
                                & "#ifdef MBO_BIG"                             & LF
                                & "   unsigned lo : 4;"                        & LF
                                & "#endif"                                     & LF
                                & "};"                                         & LF
                                & "int plain (struct bits *b);");
      make ("mb/elsewhere.h",     "#include <s4g_mbo.h>"                       & LF
                                & "struct bits"                                & LF
                                & "{"                                          & LF
                                & "#ifdef MBO_NOWHERE"                         & LF     -- but not where it defines none of them,
                                & "   unsigned hi : 4;"                        & LF
                                & "#endif"                                     & LF
                                & "};"                                         & LF
                                & "int elsewhere (struct bits *b);");
      make ("mb/compared.h",      "#include <s4g_mbo.h>"                       & LF
                                & "struct bits"                                & LF
                                & "{"                                          & LF
                                & "#if MBO_ORDER == MBO_BIG"                   & LF     -- unless a condition compares two of them.
                                & "   unsigned hi : 4;"                        & LF
                                & "#endif"                                     & LF
                                & "};"                                         & LF
                                & "int compared (struct bits *b);");

      make ("mb/reached.h",       "#include <s4g_mbo.h>"                       & LF
                                & "#define OWN_LIM (MBO_SIZE + sizeof (int))"  & LF
                                & "struct bits"                                & LF
                                & "{"                                          & LF
                                & "#if OWN_LIM < 99"                           & LF     -- And so one which the body of the header's own names.
                                & "   unsigned hi : 4;"                        & LF
                                & "#endif"                                     & LF
                                & "};"                                         & LF
                                & "int reached (struct bits *b);");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("mb_pc"));
      Text      := to_Draft ([full ("mb/use.h")])      .Text;
      Plain     := to_Draft ([full ("mb/plain.h")])    .Text;
      Elsewhere := to_Draft ([full ("mb/elsewhere.h")]).Text;
      Compared  := to_Draft ([full ("mb/compared.h")]) .Text;
      Reached   := to_Draft ([full ("mb/reached.h")])  .Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (Comment /= 0,                                   "the draft should tell why it defines them ... failed !");
      assert (has ("%define MBO_ORDER MBO_LITTLE %enddef"),   "one which a structure tests should be ... failed !");
      assert (has ("%define MBO_BIG 4321 %enddef"),           "so should another ... failed !");
      assert (has ("%define MBO_LITTLE 1234 %enddef"),        "and one which its body names ... failed !");
      assert (has ("%define MBO_SIZE 64 %enddef"),            "and one which the body of the header's own names ... failed !");
      assert (Index (Text, "define OWN_")     = 0,            "but not the header's own ... failed !");
      assert (Index (Text, "MBO_VIA")         = 0,            "but not one whose body names a macro with parameters ... failed !");
      assert (Index (Text, "MBO_CALL")        = 0,            "nor that macro ... failed !");
      assert (Index (Text, "define OWN_FLAG") = 0,            "nor the header's own ... failed !");
      assert (Index (Text, "define __GNUC__") = 0,            "nor gcc's own ... failed !");
      assert (Index (Text, "__cpp_lib_mbo")   = 0,            "nor one of the features of the C++ library ... failed !");
      assert (Index (Text, "MBO_OUTSIDE")     = 0,            "nor one outside a structure ... failed !");
      assert (Comment < Index (Text, "%include ""use.h"""),   "they should be ahead of the headers ... failed !");
      assert (Index (Plain, LF & "%define MBO_ORDER MBO_LITTLE %enddef" & LF) /= 0,
              "where gcc is not asked for more, one which the other library's header defines should be ... failed !");
      assert (Index (Plain, LF & "%define MBO_BIG 4321 %enddef" & LF) /= 0,
              "so should another ... failed !");
      assert (Index (Elsewhere, "define MBO_") = 0,           "none should be where it defines none of them ... failed !");
      assert (Index (Compared, LF & "%define MBO_ORDER MBO_LITTLE %enddef" & LF) /= 0,
              "but they should where a condition compares two of them ... failed !");
      assert (Index (Reached, LF & "%define MBO_SIZE 64 %enddef" & LF) /= 0,
              "or names one by the body of the header's own ... failed !");
      assert (Index (Reached, "define OWN_LIM") = 0,          "but not that ... failed !");
      assert (Index (Reached, "sizeof")         = 0,          "nor a keyword of its body ... failed !");
   end Members_Test;



   procedure Calls_Test
   --
   -- A condition which calls a macro of another library with its arguments, which swig4ada
   -- takes for false, as boost asio's config.hpp chooses epoll by 'LINUX_VERSION_CODE >=
   -- KERNEL_VERSION (2,5,45)', of the <linux/version.h> which it includes within '#if defined
   -- (__linux__)', has that macro and the names which it tests defined ahead of the headers as
   -- gcc defines them, with those which their bodies name.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      Text : unbounded_String;
      Own  : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

      function Comment return Natural
      is (Index (Text, "// the headers test where they call a macro of one, are defined as gcc defines them."));

   begin
      make ("cl_pc/s4g_clo.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_clo" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                & "Cflags: -I${prefix}/cl_oth");
      make ("cl_oth/s4g_clo.h",   "#define CLO_CODE 300"                            & LF     -- Another library,
                                & "#define CLO_VERSION(a) ((a) * CLO_UNIT)"         & LF     -- whose body names another,
                                & "#define CLO_UNIT 100"                            & LF
                                & "#define CLO_UNUSED 1");
      make ("cl/use.h",           "#if defined (__linux__)"                         & LF     -- which gcc reads, as it defines __linux__,
                                & "#include <s4g_clo.h>"                            & LF
                                & "#endif"                                          & LF
                                & "#define OWN_FLAG 1"                              & LF
                                & "#if CLO_CODE >= CLO_VERSION (2) && OWN_FLAG"     & LF     -- and whose macro a condition calls.
                                & "int linux_only (void);"                          & LF
                                & "#endif"                                          & LF
                                & "int use (void);");
      make ("cl/own.h",           "#include <s4g_clo.h>"                            & LF
                                & "#define OWN_CHECK(a) (a)"                        & LF
                                & "#if OWN_CHECK (1) && CLO_CODE"                   & LF     -- Not where it calls but its own.
                                & "int own_only (void);"                            & LF
                                & "#endif"                                          & LF
                                & "int own (void);");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("cl_pc"));
      Text := to_Draft ([full ("cl/use.h")]).Text;
      Own  := to_Draft ([full ("cl/own.h")]).Text;

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (Comment /= 0,                                        "the draft should tell why it defines them ... failed !");
      assert (has ("#define CLO_VERSION(a) ((a) * CLO_UNIT)"),     "the macro called should be ... failed !");
      assert (has ("%define CLO_CODE 300 %enddef"),                "and one which the condition tests ... failed !");
      assert (has ("%define CLO_UNIT 100 %enddef"),                "and one which its body names ... failed !");
      assert (Index (Text, "CLO_UNUSED")      = 0,                 "but not one which neither names ... failed !");
      assert (Index (Text, "define OWN_FLAG") = 0,                 "nor the header's own ... failed !");
      assert (Comment < Index (Text, "%include ""use.h"""),        "they should be ahead of the headers ... failed !");
      assert (Index (Own, "where they call a macro of one") = 0,   "none should be where the header calls but its own ... failed !");
   end Calls_Test;



   procedure Umbrella_Test
   --
   -- A macro which a header of the library defines ahead of including the others, without
   -- which they stop at an '#error', is defined ahead of them, in the code and for swig4ada,
   -- and the code includes that header ahead of it, as they may use what it includes ahead of
   -- them, as Eigen's src/BVH/*.h do what unsupported/Eigen/BVH includes of Eigen/Core.
   --
   is
      Text : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

      function at_Line (Part : in String) return Natural     -- Where a line begins with the Part, else 0.
      is (Index (Text, LF & Part));

      Check : constant String :=   "#if !defined (__LIB_H_INSIDE__) && !defined (LIB_COMPILATION)" & LF     -- As GTK's.
                                 & "#error ""Only <lib/lib.h> can be included directly.""" & LF & "#endif" & LF;
   begin
      make ("um/include/lib/lib.h",      "#ifndef LIB_H" & LF & "#define LIB_H" & LF & "#define __LIB_H_INSIDE__" & LF
                                       & "#include <lib/a.h>" & LF & "#include <lib/b.h>" & LF & "#undef __LIB_H_INSIDE__" & LF & "#endif");
      make ("um/include/lib/a.h",        Check & "int a (void);");
      make ("um/include/lib/b.h",        Check & "#ifndef LIB_B_H" & LF & "#define LIB_B_H" & LF     -- Its guard after the #error, as GTK 3's.
                                       & "#include <lib/a.h>" & LF & "int b (void);" & LF & "#endif");
      make ("um/include/lib/inner.h",    "int inner (void);" & LF & "#define __LIB_H_INSIDE__ 2");     -- Ahead of lib.h, but not of an include.

      Text := to_Draft ([full ("um/include/lib/b.h")]).Text;

      assert (has ("#define __LIB_H_INSIDE__     // The headers stop at an #error without it, which ""lib/lib.h"" defines ahead of including them."),
              "the code should define it, with why ... failed !");
      assert (at_Line ("#define __LIB_H_INSIDE__ ") < at_Line ("#include ""lib/b.h"""),   "ahead of its includes ... failed !");
      assert (has ("#include ""lib/lib.h""     // As the headers use what it includes ahead of them."),
              "the code should include the header which defines it ... failed !");
      assert (at_Line ("#include ""lib/lib.h""") < at_Line ("#define __LIB_H_INSIDE__ "),   "ahead of the macro, which it undefines ... failed !");
      assert (has ("// So too would swig4ada stop at the #error without these, as the code above has them." & LF & "#define __LIB_H_INSIDE__"),
              "and so should swig4ada ... failed !");
      assert (at_Line ("#define __LIB_H_INSIDE__" & LF) < at_Line ("%include ""lib/b.h"""),   "ahead of the headers ... failed !");
      assert (Index (Text, "LIB_COMPILATION") = 0,                                           "not one which no header defines ... failed !");
      assert (Index (Text, "__LIB_H_INSIDE__ 2") = 0,                                        "nor as one which does not ahead of an include ... failed !");

      Text := to_Draft ([full ("um/include/lib/a.h")]).Text;     -- Which has no guard, so lib.h, which includes it, would have it twice.

      assert (has ("#define __LIB_H_INSIDE__     // The headers stop at an #error without it, which ""lib/lib.h"" defines ahead of including them."),
              "the code should define it ... failed !");
      assert (Index (Text, "#include ""lib/lib.h""") = 0,   "but not include the header which defines it ... failed !");

      make ("um/include/lib/v.h",        "#if !defined V_INSIDE" & LF & "#error ""v""" & LF & "#endif" & LF & "int v (void);");
      make ("um/include/lib/vs.h",       "#define V_INSIDE 1" & LF & "#include <lib/v.h>");

      Text := to_Draft ([full ("um/include/lib/v.h")]).Text;

      assert (has ("#define V_INSIDE 1     // The headers stop at an #error without it, which ""lib/vs.h"" defines ahead of including them."),
              "a value should be defined in the code ... failed !");
      assert (has ("%define V_INSIDE 1 %enddef"),   "and for swig4ada, not as a constant of the module ... failed !");

      Text := to_Draft ([full ("um/include/lib/inner.h"), full ("um/include/lib/v.h")]).Text;     -- Not first of the draft.
      assert (has ("%define V_INSIDE 1 %enddef"),   "one which a later header needs should be defined ... failed !");

      make ("um/include/lib/sub/c.h",    "#ifndef SUB_IN" & LF & "#error ""c""" & LF & "#endif" & LF & "int c (void);");
      make ("um/include/lib/sub/sub.h",  "#define SUB_IN 2" & LF & "#include <lib/sub/c.h>");
      make ("um/include/lib/all.h",      "#define SUB_IN 1" & LF & "#include <lib/sub/c.h>");

      Text := to_Draft ([full ("um/include/lib/sub/c.h")]).Text;
      assert (has ("%define SUB_IN 2 %enddef"),   "the nearest should be taken ... failed !");

      make ("um/include/lib/Mod",        "#ifndef MOD_H" & LF & "#define MOD_H" & LF & "#include ""src/m.h""" & LF & "#endif");     -- As Eigen's modules.
      make ("um/include/lib/src/m.h",    "#ifndef MOD_H" & LF & "#error ""Please include lib/Mod""" & LF & "#endif" & LF & "int m (void);");

      Text := to_Draft ([full ("um/include/lib/src/m.h")]).Text;
      assert (has ("#define MOD_H     // The headers stop at an #error without it, which ""lib/Mod"" defines ahead of including them."),
              "a header without an extension should be read ... failed !");

      make ("um/include/skb/skb.h",      "#define SKB_INSIDE" & LF & "#include <skb/cfg.h>");
      make ("um/include/skb/cfg.h",      "#ifndef SKB_INSIDE" & LF & "#error ""Only <skb/skb.h>""" & LF & "#endif" & LF & "typedef int Cfg;");
      make ("um/include/ska/s.h",        "#include <skb/cfg.h>" & LF & "Cfg s (void);");     -- As gsk's headers include gdk/gdkconfig.h.

      Text := to_Draft ([full ("um/include/ska/s.h")]).Text;
      assert (has ("#define SKB_INSIDE"),   "one beside the header with the #error should be found ... failed !");

      make ("um/include/lib/z.h",        "#ifndef Z_H" & LF & "#define Z_H" & LF & "int z (void);" & LF & "#endif");
      make ("um/include/lib/y.h",        "#ifndef Z_H" & LF & "#error ""include z.h first""" & LF & "#endif" & LF & "int y (void);");
      make ("um/include/lib/w.h",        "#define Z_H" & LF & "#include <lib/y.h>");

      Text := to_Draft ([full ("um/include/lib/y.h"), full ("um/include/lib/z.h")]).Text;     -- Which is ordered after y.h.

      assert (at_Line ("%include ""lib/y.h""") < at_Line ("%include ""lib/z.h"""),   "y.h should be ordered first ... failed !");
      assert (Index (Text, "define Z_H") = 0,   "not the guard of a header of the draft, which it would hide ... failed !");

      make ("um/include/lib/q1.h",       "#define QA" & LF & "int q1 (void);");
      make ("um/include/lib/q2.h",       "#if !defined (QA) && !defined (QB)" & LF & "#error ""q""" & LF & "#endif" & LF & "int q2 (void);");
      make ("um/include/lib/qs.h",       "#define QB" & LF & "#include <lib/q2.h>");

      Text := to_Draft ([full ("um/include/lib/q1.h"), full ("um/include/lib/q2.h")]).Text;     -- As q1.h, ahead of q2.h, clears it.
      assert (Index (Text, "define QB") = 0,   "none where a header ahead clears the #error ... failed !");

      make ("um/include/lib/e1.h",       "#ifndef M1" & LF & "#error ""e1""" & LF & "#endif" & LF & "int e1 (void);");
      make ("um/include/lib/e2.h",       "#if !defined (M1) && !defined (M2)" & LF & "#error ""e2""" & LF & "#endif" & LF & "int e2 (void);");
      make ("um/include/lib/u1.h",       "#define M1" & LF & "#include <lib/e1.h>");
      make ("um/include/lib/u2.h",       "#define M2" & LF & "#include <lib/e2.h>");

      Text := to_Draft ([full ("um/include/lib/e1.h"), full ("um/include/lib/e2.h")]).Text;

      assert (has ("#define M1"),               "M1 should be defined ... failed !");
      assert (Index (Text, "define M2") = 0,    "but not M2, as M1 clears both ... failed !");

      make ("um/include/lib/lib.i",      "%module lib_c");

      Text := to_Draft (Headers => [full ("um/include/lib/a.h")],
                        Modules => [module_From ("um/include/lib/lib.i", "-D__LIB_H_INSIDE__")]).Text;
      assert (Index (Text, "So too") = 0,   "not one of the options ... failed !");

      Text := to_Draft ([full ("um/include/lib/inner.h")]).Text;
      assert (Index (Text, "So too") = 0,   "none where no header stops at an #error ... failed !");
   end Umbrella_Test;



   procedure own_Errors_Test
   --
   -- A header which stops swig4ada at an '#error' where SWIG is defined, which the compiler of
   -- the wrapper does not define, as protobuf's arena.h, is read with SWIG undefined.
   --
   is
      Text : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

      function at_Line (Part : in String) return Natural     -- Where a line begins with the Part, else 0.
      is (Index (Text, LF & Part));
   begin
      make ("sw/include/pb/arena.h",   "#ifdef SWIG" & LF & "#error ""You cannot SWIG proto headers""" & LF & "#endif" & LF
                                     & "struct Arena { int size; };");
      make ("sw/include/pb/other.h",   "#ifndef SWIG" & LF & "int unseen (void);" & LF & "#endif" & LF & "int seen (void);");
      make ("sw/include/pb/msg.h",     "#include ""pb/arena.h""" & LF & "#include ""pb/other.h""" & LF & "struct Arena *msg (void);");

      Text := to_Draft ([full ("sw/include/pb/msg.h")]).Text;

      assert (has ("// swig4ada defines SWIG, which the compiler of the wrapper does not, and ""pb/arena.h"""),   "the draft should tell why ... failed !");
      assert (has ("#undef SWIG"),                                                     "it should undefine SWIG ... failed !");
      assert (at_Line ("#undef SWIG") < at_Line ("%include ""pb/arena.h"""),           "ahead of the headers ... failed !");
      assert (has ("%import  ""pb/other.h""     // 2 functions"),                      "and read them so itself ... failed !");

      make ("sw/include/pb/only.h",    "#ifdef SWIG" & LF & "int for_swig (void);" & LF & "#endif" & LF & "int only (void);");
      make ("sw/include/pb/gcc.h",     "#ifndef SWIG" & LF & "#error ""not for a compiler""" & LF & "#endif" & LF & "int gcc (void);");

      Text := to_Draft ([full ("sw/include/pb/only.h"), full ("sw/include/pb/gcc.h")]).Text;
      assert (Index (Text, "undef SWIG") = 0,   "not where no '#error' is seen where SWIG is defined ... failed !");
   end own_Errors_Test;



   procedure Layout_Test
   --
   -- The macros of the data of the platform which a header tests are defined ahead of the
   -- headers, as gcc defines them, as swig4ada defines none, and would lay out the types of
   -- the header otherwise.
   --
   is
      Layout : constant swig4ada_GUI.Header.Definition_Map := swig4ada_GUI.Compiler.layout_Macros;
      Order  : constant String := Layout ("__BYTE_ORDER__");                -- '__BYTE_ORDER__ __ORDER_LITTLE_ENDIAN__', or as the platform has it.
      Named  : constant String := Order (Order'First + 15 .. Order'Last);    -- The macro which its body names.
      Text   : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

      function Count (Part : in String) return Natural
      is (ada.Strings.fixed.Count (to_String (Text), Part));

      function Comment return Natural
      is (Index (Text, "// swig4ada defines no macro of a compiler, so these of the data of the platform"));

   begin
      make ("lay/md.h",       "#if __SIZEOF_LONG__ == 8"                         & LF & "typedef unsigned int C32;"  & LF     -- As X11's Xmd.h,
                            & "#else"                                            & LF & "typedef unsigned long C32;" & LF & "#endif" & LF
                            & "#if __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__"       & LF & "struct P { char hi, lo; };" & LF     -- with what its
                            & "#else"                                            & LF & "struct P { char lo, hi; };" & LF & "#endif" & LF     -- body names,
                            & "#ifdef __SIZEOF_INT128__"                         & LF & "typedef __int128 big;"      & LF & "#endif" & LF     -- not of a type
                            & "#if __FLT_MAX__ > 0"                              & LF & "int f (void);"              & LF & "#endif" & LF     -- which swig4ada
                            & "#ifndef __CHAR_BIT__"                             & LF & "#define __CHAR_BIT__ 8"     & LF & "#endif" & LF     -- does not parse,
                            & "#if __CHAR_BIT__ != 8"                            & LF & "int odd (void);"            & LF & "#endif" & LF     -- nor a floating
                            & "#ifdef __linux__"                                 & LF & "int lin (void);"            & LF & "#endif" & LF     -- one, nor one which
                            & "C32 md (void);");                                                                                         -- it defines, nor the system.
      Text := to_Draft ([full ("lay/md.h")]).Text;

      assert (Comment /= 0,                                                               "the draft should tell why it defines them ... failed !");
      assert (has (swig4ada_GUI.Module.define_Line (Layout ("__SIZEOF_LONG__"))),         "__SIZEOF_LONG__ should be defined ... failed !");
      assert (has (swig4ada_GUI.Module.define_Line (Layout ("__BYTE_ORDER__"))),          "__BYTE_ORDER__ should be defined ... failed !");
      assert (has (swig4ada_GUI.Module.define_Line (Layout ("__ORDER_LITTLE_ENDIAN__"))), "and what its body names ... failed !");
      assert (has (swig4ada_GUI.Module.define_Line (Layout ("__ORDER_BIG_ENDIAN__"))),    "and what it is tested with ... failed !");
      assert (Index (Text, "__SIZEOF_INT128__") = 0,                                      "__SIZEOF_INT128__ should not be defined ... failed !");
      assert (Index (Text, "__FLT_MAX__")       = 0,                                      "nor __FLT_MAX__ ... failed !");
      assert (Index (Text, "__CHAR_BIT__")      = 0,                                      "nor one which the header defines ... failed !");
      assert (Index (Text, "__linux__")         = 0,                                      "nor the system ... failed !");
      assert (Comment < Index (Text, "%include ""md.h"""),                                "they should be ahead of the headers ... failed !");

      make ("lay/md.i",       "%module md_c");

      Text := to_Draft (Headers => [full ("lay/md.h")],
                        Modules => [module_From ("lay/md.i", "-D__SIZEOF_LONG__=8")]).Text;
      assert (Index (Text, "define __SIZEOF_LONG__") = 0,   "nor one of the options ... failed !");

      make ("lay/both.h",     "#include <stdint.h>"                                                & LF
                            & "#if UINT32_MAX == __UINT32_MAX__"                                   & LF & "int u (void);"   & LF & "#endif" & LF     -- Once where it is
                            & "#if __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__"                      & LF & "int le (void);"  & LF                     -- a limit's body too,
                            & "#elif __BYTE_ORDER__ != __ORDER_BIG_ENDIAN__"                       & LF & "#error ""order""" & LF & "#endif" & LF     -- or clears an '#error'.
                            & "int both (void);");
      Text := to_Draft ([full ("lay/both.h")]).Text;

      assert (Count ("define __UINT32_MAX__") = 1,   "__UINT32_MAX__ should be defined once ... failed !");
      assert (Count ("define __BYTE_ORDER__") = 1,   "__BYTE_ORDER__ should be defined once ... failed !");

      make ("lay/own.h",      "#ifdef _MSC_VER"                  & LF & "#define __BYTE_ORDER__ 1234" & LF & "#endif" & LF     -- Where the header defines it,
                            & "#ifndef __BYTE_ORDER__"           & LF & "#error ""order"""            & LF & "#endif" & LF     -- an '#error' may have it, but
                            & "#if __ORDER_LITTLE_ENDIAN__ > 0"  & LF & "int le (void);"              & LF & "#endif" & LF     -- not again what its body names.
                            & "int own (void);");
      Text := to_Draft ([full ("lay/own.h")]).Text;

      assert (Count ("define __BYTE_ORDER__ ") = 1,                                       "__BYTE_ORDER__ should be defined for the '#error' ... failed !");
      assert (Count ("define " & Named & " ") = 1,                                       "what its body names should be defined once ... failed !");

      make ("lay/none.h",     "int none (void);");
      Text := to_Draft ([full ("lay/none.h")]).Text;
      assert (Comment = 0,   "none should be defined where none is tested ... failed !");
   end Layout_Test;



   procedure missing_Types_Test
   --
   -- A header which another of the library declares the types of, which it uses without
   -- including it, is included ahead of it, as gcc and swig4ada would not know them else: of
   -- the folders from it up to its root first, and else of the rest of the library's tree.
   --
   is
      Text : unbounded_String;

      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

      function at_Line (Part : in String) return Natural     -- Where a line begins with the Part, else 0.
      is (Index (Text, LF & Part));

   begin
      make ("mt/include/mt/types.h",    "typedef unsigned char M8;"  & LF & "typedef unsigned short M16;");
      make ("mt/include/mt/ext/fwd.h",  "typedef unsigned char M8;");                                           -- Nearer, but of fewer.
      make ("mt/include/mt/ext/use.h",  "struct R { M8 a; M16 b; };" & LF & "int use (M8 x);");

      Text := to_Draft ([full ("mt/include/mt/ext/use.h")]).Text;

      assert (has ("#include ""mt/types.h""     // The others use its M16 and M8 without including it."),
              "the header of their types should be included, with why ... failed !");
      assert (at_Line ("#include ""mt/types.h""") < at_Line ("#include ""mt/ext/use.h"""),   "it should be ahead of the code's ... failed !");
      assert (at_Line ("%import  ""mt/types.h""") < at_Line ("%include ""mt/ext/use.h"""),   "and of swig4ada's ... failed !");
      assert (Index (Text, "fwd.h") = 0,                                                      "the header of fewer should not be ... failed !");

      make ("mt/include/mt/ext/win.h",  "#ifdef _WIN32" & LF & "typedef int Flag;" & LF & "#endif");     -- Nearer, but not seen by gcc.
      make ("mt/include/mt/flag.h",     "#define Flag int");
      make ("mt/include/mt/ext/flg.h",  "int flg (Flag f);");

      Text := to_Draft ([full ("mt/include/mt/ext/flg.h")]).Text;

      assert (has ("#include ""mt/flag.h""     // The others use its Flag without including it."),   "a macro should count ... failed !");
      assert (Index (Text, "win.h") = 0,                                                             "one which gcc does not see should not ... failed !");

      make ("mt/include/mt/api.h",      "#ifdef __cplusplus" & LF & "#define MT_BEGIN extern ""C"" {" & LF & "#else" & LF & "#define MT_BEGIN"     -- As Xfuncproto.h's
                                      & LF & "#endif");                                                                                   -- _XFUNCPROTOBEGIN.
      make ("mt/include/mt/ext/beg.h",  "MT_BEGIN" & LF & "void beg (void);");

      Text := to_Draft ([full ("mt/include/mt/ext/beg.h")]).Text;

      assert (has ("#include ""mt/api.h""     // The others use its MT_BEGIN without including it."),
              "a macro alone ahead of a declaration, defined in each part of an '#if', should count ... failed !");

      make ("mt/include/mt/mac.h",      "#define MT_TYPE(T) typedef struct _ ## T *T");     -- As z3_macros.h's DEFINE_TYPE, which z3_api.h uses
      make ("mt/include/mt/ext/th.h",   "MT_TYPE (Thing);" & LF & "Thing th (void);");       -- without including it.

      Text := to_Draft ([full ("mt/include/mt/ext/th.h")]).Text;

      assert (has ("#include ""mt/mac.h""     // The others use its MT_TYPE without including it."),
              "a macro which gcc reads as a function without a type should count ... failed !");

      make ("mt/include/mt/mangle.h",   "#define MT_GLOBAL(name, NAME) name ## _");                          -- As cblas_mangling.h's F77_GLOBAL, which
      make ("mt/include/mt/ext/f77.h",  "#define MT_ROT MT_GLOBAL (srot, SROT)" & LF                          -- cblas_f77.h uses without including it.
                                      & "void MT_ROT (const int *n, float *x);");

      Text := to_Draft ([full ("mt/include/mt/ext/f77.h")]).Text;

      assert (has ("#include ""mt/mangle.h""     // The others use its MT_GLOBAL without including it."),
              "a macro which gcc reads as a function which returns one should count ... failed !");

      make ("mt/include/mt/u32.h",      "typedef unsigned int U32;");
      make ("mt/include/mt/ext/wire.h", "#include ""mt/u32.h""" & LF & "#define U32 unsigned" & LF & "struct W { U32 w; };" & LF & "#undef U32");
      make ("mt/include/mt/ext/w2.h",   "#include ""wire.h""");                                                -- More include it.
      make ("mt/include/mt/ext/w3.h",   "#include ""wire.h""");
      make ("mt/include/mt/ext/u.h",    "U32 u (void);");     -- As X11's randrproto.h, whose macro is gone, though gcc then knows it.

      Text := to_Draft ([full ("mt/include/mt/ext/u.h")]).Text;

      assert (has ("#include ""mt/u32.h""     // The others use its U32 without including it."),   "the header which declares it should be ... failed !");
      assert (Index (Text, "wire.h") = 0,                                                           "not one which undefines it ... failed !");

      make ("mt/include/mt/disp.h",     "typedef struct D_ D;");
      make ("mt/include/mt/ext/srv.h",  "typedef struct D_ D;");     -- Nearer, as X11's XKBsrv.h, but which none includes,
      make ("mt/include/mt/ext/c1.h",   "#include ""mt/disp.h""");   -- where others include that of the library.
      make ("mt/include/mt/ext/c2.h",   "#include <mt/disp.h>");
      make ("mt/include/mt/ext/cl.h",   "int cl (D *d);");

      Text := to_Draft ([full ("mt/include/mt/ext/cl.h")]).Text;

      assert (has ("#include ""mt/disp.h""     // The others use its D without including it."),   "that which more include should be ... failed !");
      assert (Index (Text, "srv.h") = 0,                                                            "not the nearer one ... failed !");

      make ("mt/include/mt/ext/use.hpp", "struct R { M8 a; };");

      Text := to_Draft ([full ("mt/include/mt/ext/use.hpp")]).Text;
      assert (Index (Text, "without including") = 0,   "a draft of C++ should not be looked over ... failed !");

      -- But a header of C++ which includes nothing, and which g++ stops at alone, is read where
      -- a header which includes it does, after what that includes ahead of it, as HDF5's
      -- H5IntType.h is where H5Cpp.h includes it, after H5api_adpt.h's H5CPP_DLL.
      --
      make ("hc/include/hc/api.hpp",   "#pragma once" & LF & "#define HC_API");
      make ("hc/include/hc/base.hpp",  "#pragma once" & LF & "namespace hc { class HC_API Base { public: int b; }; }");
      make ("hc/include/hc/leaf.hpp",  "#pragma once" & LF & "namespace hc { class HC_API Leaf : public Base { public: int f (); }; }");
      make ("hc/include/hc/plain.hpp", "#pragma once" & LF & "namespace hc { int plain (); }");
      make ("hc/include/hc/last.hpp",  "#pragma once" & LF & "namespace hc { class HC_API Last : public Leaf { }; }");
      make ("hc/include/hc/all.hpp",   "#pragma once"                    & LF
                                     & "#include ""api.hpp"""            & LF
                                     & "#include ""base.hpp"""           & LF
                                     & "#include ""plain.hpp"""          & LF
                                     & "#include ""leaf.hpp"""           & LF
                                     & "#include ""last.hpp""");
      make ("hc/include/hc/some.hpp",  "#pragma once" & LF & "#ifdef HC_SOME" & LF & "#include ""leaf.hpp""" & LF & "#endif");     -- Only on some condition.

      Text := to_Draft ([full ("hc/include/hc/leaf.hpp")]).Text;

      assert (has ("#include ""hc/all.hpp""     // ""hc/leaf.hpp"" uses what it includes ahead of it, without including it."),
              "the header which includes it should be included, with why ... failed !");
      assert (at_Line ("%include ""hc/base.hpp""") < at_Line ("%include ""hc/leaf.hpp"""),   "it should be read where that includes it ... failed !");
      assert (at_Line ("%include ""hc/leaf.hpp""") < at_Line ("%include ""hc/last.hpp"""),   "and before what that includes after it ... failed !");
      assert (Index (Text, "some.hpp") = 0,                                                    "not one which includes it on some condition ... failed !");

      Text := to_Draft ([full ("hc/include/hc/plain.hpp")]).Text;
      assert (Index (Text, "all.hpp") = 0,   "nor where g++ reads the header alone ... failed !");

      make ("mt/include/base.h",        "typedef int BASE_T;");                           -- At the root, which is not of the system,
      make ("mt/include/mt/size.h",     "#define PAD_N 4");                               -- or a value.
      make ("mt/include/mt/ext/b.h",    "struct B { BASE_T b; char pad [PAD_N]; };");

      Text := to_Draft ([full ("mt/include/mt/ext/b.h")]).Text;

      assert (has ("#include ""base.h""        // The others use its BASE_T without including it."),   "one at the root should be ... failed !");
      assert (has ("#include ""mt/size.h""     // The others use its PAD_N without including it."),    "and that of a value ... failed !");
      assert (at_Line ("#include ""mt/size.h""") < at_Line ("#include ""base.h"""),                      -- That of the nearer folder first.
              "one after which gcc knows as much ahead of the Added as after them should be after ... failed !");

      make ("mt/include/mt/types.i",    "%module types_c" & LF & "%include ""mt/types.h""");

      Text := to_Draft (Headers => [full ("mt/include/mt/ext/use.h")],
                        Modules => [module_From ("mt/include/mt/types.i", "-I" & full ("mt/include"))]).Text;

      assert (has ("#include ""mt/types.h""     // The others use its M16 and M8 without including it."),   "the code should include that of a module ... failed !");
      assert (Index (Text, "%import  ""mt/types.h""") = 0,                                                    "but not swig4ada, which has the module's ... failed !");

      make ("mt/include/mt/sess.h",     "#include ""missing.h""" & LF & "typedef int PS;");     -- As php's session/php_session.h, which
      make ("mt/include/mt/ext/ps.h",   "int ps (PS p);");                                         -- gcc stops in, so tells of nothing.

      Text := to_Draft ([full ("mt/include/mt/ext/ps.h")]).Text;
      assert (Index (Text, "sess.h") = 0,   "a header which gcc stops in should not be included ... failed !");

      make ("mt/include/mt/ext/a_late.h",   "int late (M8 x);");                                      -- As X11's ImUtil.h, whose Display is of Xlib.h,
      make ("mt/include/mt/ext/b_brings.h", "#include ""mt/types.h""" & LF & "int brings (M16 y);");   -- which XKBlib.h, chosen after it, includes.

      Text := to_Draft ([full ("mt/include/mt/ext/a_late.h"), full ("mt/include/mt/ext/b_brings.h")]).Text;

      assert (has ("#include ""mt/types.h""     // The others use its M8 without including it."),
              "a header which the draft has already should be included ahead ... failed !");
      assert (at_Line ("#include ""mt/types.h""") < at_Line ("#include ""mt/ext/a_late.h"""),   "of the code's ... failed !");
      assert (at_Line ("%import  ""mt/types.h""") < at_Line ("%include ""mt/ext/a_late.h"""),   "and of swig4ada's ... failed !");

      make ("mt/include/mt/ext/none.h", "int none (Nothing n);");

      Text := to_Draft ([full ("mt/include/mt/ext/none.h")]).Text;
      assert (Index (Text, "without including") = 0,   "nothing should be included where no header declares it ... failed !");

      make ("mt/include/mt/ext/std.h", "uint64_t big (FILE *f);");               -- Those of the C library, as gcc tells, as brlapi_keycodes.h
      make ("mt/include/mt/compat.h",  "typedef unsigned long uint64_t;");       -- does 'uint64_t', rather than the library's own.

      Text := to_Draft ([full ("mt/include/mt/ext/std.h")]).Text;
      assert (Index (Text, "#include <stdint.h>") /= 0 and then Index (Text, "// The others use its uint64_t without including it.") /= 0,
              "the header of the C library which gcc names should be included, with why ... failed !");
      assert (Index (Text, "// The others use its FILE without including it.") /= 0,     -- Each of which gcc names.
              "so should each of them ... failed !");
      assert (Index (Text, "#include <stdint.h>") < at_Line ("#include ""mt/ext/std.h"""),   "ahead of the code's ... failed !");
      assert (Index (Text, "%include <stdint.h>") = 0 and then Index (Text, "%import  <stdint.h>") = 0,
              "but not for swig4ada, which does not read it ... failed !");
      assert (Index (Text, "compat.h") = 0,   "nor the library's own of the name ... failed !");

      make ("mt/include/mt/zapi.h",     "typedef struct { uint64_t v; } ZT;");     -- As z3_api.h, which z3_spacer.h uses the types of.
      make ("mt/include/mt/ext/zs.h",   "ZT zs (void);");

      Text := to_Draft ([full ("mt/include/mt/ext/zs.h")]).Text;

      assert (Index (Text, "#include <stdint.h>") /= 0 and then Index (Text, "compat.h") = 0,
              "the header of the C library which gcc names for one Added should be included, not the library's own ... failed !");

      make ("mt/include/mt/intrp.h",      "#ifndef INTRP_H"  & LF & "#define INTRP_H"  & LF & "typedef unsigned long Ver;" & LF & "typedef int Res;"     -- As X11's
                                        & LF & "#include ""mt/corep.h""" & LF & "#endif");                                                      -- IntrinsicP.h, which
      make ("mt/include/mt/corep.h",      "#ifndef COREP_H"  & LF & "#define COREP_H"  & LF & "typedef struct { Ver v; } CorePart;"                 -- declares the types
                                        & LF & "typedef int Part2;" & LF & "#endif");                                                         -- of CoreP.h ahead of
      make ("mt/include/mt/ext/dlgp.h",   "typedef struct { CorePart core; } DialogPart;");                                                       -- including it.

      Text := to_Draft ([full ("mt/include/mt/ext/dlgp.h")]).Text;

      assert (has ("#include ""mt/intrp.h""     // The others use its CorePart and Ver without including it."),
              "a header which declares what one Added uses should be included ahead of it, with the names of both ... failed !");
      assert (Index (Text, "#include ""mt/corep.h""") = 0,                                       "not that which it includes ... failed !");
      assert (at_Line ("%import  ""mt/intrp.h""") < at_Line ("%include ""mt/corep.h"""),           "which swig4ada sees after it ... failed !");

      make ("mt/include/mt/ext/dlgp2.h",  "typedef struct { CorePart core; Part2 p; Res r; } Dialog2;");      -- As Xaw's VendorEP.h, after whose ObjectP.h
                                                                                                               -- IntrinsicP.h gives some of what it uses.
      Text := to_Draft ([full ("mt/include/mt/ext/dlgp2.h")]).Text;

      assert (has ("#include ""mt/intrp.h""     // The others use its CorePart, Part2, Res and Ver without including it."),
              "a header after which gcc knows more ahead of the Added than after them should be ahead ... failed !");
      assert (Index (Text, "#include ""mt/corep.h""") = 0,   "and the Added which it includes should not be included ... failed !");

      make ("mt/include/mt/cyx.h",       "typedef struct { CY1 a; CY2 b; CY3 c; } CX;" & LF & "typedef int CX2;" & LF & "typedef int CZ;");
      make ("mt/include/mt/cyy.h",       "typedef int CY1;" & LF & "typedef int CY2;" & LF & "typedef int CY3;" & LF & "typedef struct { CZ z; } CYS;");
      make ("mt/include/mt/ext/cyu.h",   "int cyu (CX x, CX2 y);");

      Text := to_Draft ([full ("mt/include/mt/ext/cyu.h")]).Text;

      assert (has ("#include ""mt/cyx.h""     // The others use its CX and CX2 without including it."),   "the header of their types should be ... failed !");
      assert (Index (Text, "cyy.h") = 0,
              "but not one which ahead of the Added would use what they declare, as gcc would not know it ... failed !");

      make ("mt/include/mt/ga.h",       "#define GA_ON" & LF & "typedef int GA_T;" & LF & "typedef int GA_U;");
      make ("mt/include/mt/gb.h",       "#ifdef GA_ON" & LF & "#include ""nowhere.h""" & LF & "#endif" & LF & "typedef int GB_T;");
      make ("mt/include/mt/ext/gu.h",   "int gu (GA_T a, GA_U b, GB_T c);");

      Text := to_Draft ([full ("mt/include/mt/ext/gu.h")]).Text;

      assert (has ("#include ""mt/gb.h""     // The others use its GB_T without including it."),
              "one after which gcc stops at a fatal error, after the Added, should be ... failed !");
      assert (at_Line ("#include ""mt/gb.h""") < at_Line ("#include ""mt/ga.h"""),   "ahead of them ... failed !");

      make ("mt/include/side/pair.h",   "typedef struct { int a, b; } SidePair;");     -- In another folder of the library's tree, as mbedtls's
      make ("mt/include/mt/ext/sp.h",   "int sp (SidePair *p);");                    -- everest/x25519.h uses the mbedtls_ecp_keypair of mbedtls/ecp.h.

      Text := to_Draft ([full ("mt/include/mt/ext/sp.h")]).Text;

      assert (        Index (Text, "#include ""side/pair.h""") /= 0
              and then Index (Text, "// The others use its SidePair without including it.") /= 0,
              "a header in another folder of the library's tree should be included, with why ... failed !");
      assert (at_Line ("%import  ""side/pair.h""") < at_Line ("%include ""mt/ext/sp.h"""),   "ahead of swig4ada's ... failed !");

      make ("mt/include/mt/cmp.h",      "#ifndef CMP_H"  & LF & "#define CMP_H"  & LF & "typedef struct { struct hs h; } PAKE;" & LF & "#endif");    -- As mbedtls's
      make ("mt/include/mt/strc.h",     "#ifndef STRC_H" & LF & "#define STRC_H" & LF & "struct hs { int x; };"                                    -- crypto_struct.h,
                                      & LF & "#include ""mt/cmp.h""" & LF & "#endif");                                                            -- which psa/crypto.h
      make ("mt/include/mt/top.h",      "#ifndef TOP_H"  & LF & "#define TOP_H"  & LF & "#include ""mt/strc.h"""                                   -- includes, includes
                                      & LF & "typedef struct { PAKE p; } KDO;" & LF & "#endif");                                                  -- the composites
      make ("mt/include/mt/ext/xtra.h", "int xtra (PAKE *p, KDO *k);");                                                                           -- after what they use.

      Text := to_Draft ([full ("mt/include/mt/ext/xtra.h")]).Text;

      assert (has ("#include ""mt/top.h""     // The others use its KDO and PAKE without including it."),
              "one Added which includes another ahead of it should be put ahead of it ... failed !");
      assert (Index (Text, "#include ""mt/cmp.h""") = 0,                                   "and the other should not be included ... failed !");
      assert (at_Line ("%include ""mt/strc.h""") < at_Line ("%include ""mt/cmp.h"""),       "but read where it includes it ... failed !");
   end missing_Types_Test;



   procedure beside_Root_Test
   --
   -- A header which includes nothing that shows the folder which it is included from has that
   -- which the most of the headers beside it show, where it is below the folder named
   -- 'include' that it is in, as gimp's libgimpwidgets/*.h, whose others include
   -- <libgimpconfig/...>, of /usr/include/gimp-3.0. Those of its extension, as oneDNN's
   -- src/common has but '.hpp' files, else the '.h' files.
   --
   is
      the_Draft : Item;

      function has (Line : in String) return Boolean
      is (Index (the_Draft.Text, LF & Line & LF) /= 0);

   begin
      make ("bs/include/lib/c/ctypes.h",  "typedef int CInt;");
      make ("bs/include/lib/w/types.h",   "#include <c/ctypes.h>");                               -- From bs/include/lib,
      make ("bs/include/lib/w/all.h",     "#include <w/types.h>" & LF & "#include <w/view.h>");   -- as more show,
      make ("bs/sys9/types.h",            "typedef int T9;");
      make ("bs/include/lib/w/sys.h",     "#include <sys9/types.h>");                             -- than show a folder above.
      make ("bs/include/lib/w/view.h",    "int view (int x);");

      the_Draft := to_Draft ([full ("bs/include/lib/w/view.h")]);

      assert (has ("%include ""w/view.h"""),                                  "it should be named from the folder which they show ... failed !");
      assert (Index (the_Draft.Options, "-I" & full ("bs/include/lib")) /= 0,   "which should be given ... failed !");

      make ("bs/include/cu/curl/curl.h",  "#include <sys9/types.h>");     -- Where more show a folder above,
      make ("bs/include/cu/curl/multi.h", "#include <sys9/types.h>");     -- as TensorFlow's copy of curl,
      make ("bs/include/cu/curl/urlapi.h", "#include <curl/curl.h>");
      make ("bs/include/cu/curl/easy.h",  "int easy (int x);");

      the_Draft := to_Draft ([full ("bs/include/cu/curl/easy.h")]);
      assert (has ("%include ""cu/curl/easy.h"""),   "it should be named from the folder named 'include' ... failed !");

      make ("bs/include/eig/src/bvh/check.h", "#ifndef EIG_BVH_H" & LF & "#error ""Include eig/BVH.""" & LF & "#endif");
      make ("bs/include/eig/src/bvh/kd.h",    "#include ""./check.h""" & LF & "int kd (void);");     -- Its own folder,
      make ("bs/include/eig/BVH",             "#define EIG_BVH_H" & LF & "#include ""src/bvh/check.h""" & LF & "#include ""src/bvh/kd.h""");

      the_Draft := to_Draft ([full ("bs/include/eig/src/bvh/check.h")]);

      assert (has ("%include ""eig/src/bvh/check.h"""),   "one which shows its own folder should not count ... failed !");
      assert (Index (the_Draft.Text, "EIG_BVH_H") /= 0,    "as the macro of the '#error' is found above it ... failed !");

      the_Draft := to_Draft ([full ("bs/include/eig/src/bvh/kd.h")]);     -- Nor the header's own include of './'.

      assert (has ("%include ""eig/src/bvh/kd.h"""),      "one which includes './' should not be named from its own folder ... failed !");
      assert (Index (the_Draft.Text, "EIG_BVH_H") /= 0,    "as the macro of the '#error' is found above it ... failed !");

      make ("bs/include/dn/src/common/c.hpp", "int c;");                                            -- Those of its extension, as
      make ("bs/include/dn/src/common/b.hpp", "#include ""common/c.hpp""");                         -- oneDNN's src/common has but
      make ("bs/include/dn/src/common/d.hpp", "#include ""common/c.hpp""");                         -- '.hpp' files,
      make ("bs/include/dn/src/common/x.h",   "#include <sys9/types.h>");                           -- not one of another.
      make ("bs/include/dn/src/common/a.hpp", "#include ""c.hpp""" & LF & "int a (void);");

      the_Draft := to_Draft ([full ("bs/include/dn/src/common/a.hpp")]);
      assert (has ("%include ""common/a.hpp"""),   "it should be named from the folder which those of its extension show ... failed !");

      make ("bs/include/pb/upb/base/s.h",    "#include ""upb/base/t.h""");                     -- Else the '.h' files, as upb's
      make ("bs/include/pb/upb/base/t.h",    "int t;");                                        -- base/status.hpp is the only
      make ("bs/include/pb/upb/base/st.hpp", "#include ""t.h""" & LF & "int st (void);");      -- '.hpp' of its folder.

      the_Draft := to_Draft ([full ("bs/include/pb/upb/base/st.hpp")]);
      assert (has ("%include ""upb/base/st.hpp"""),   "it should be named from the folder which the '.h' files show ... failed !");
   end beside_Root_Test;



   procedure Outside_Test
   --
   -- A header which uses what another library declares, without including it, as the library's
   -- headers which include it include that first, is given that library's header in the code,
   -- ahead of the others: gimp's libgimpwidgets/*.h use GTK's and GLib's types, which
   -- libgimp/gimpui.h includes <gtk/gtk.h> for, ahead of gimpwidgets.h, which includes them.
   --
   is
      had_Path : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
      old_Path : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");

      the_Draft : Item;

      function has (Line : in String) return Boolean
      is (Index (the_Draft.Text, LF & Line & LF) /= 0);

      function at_Line (Part : in String) return Natural     -- Where a line begins with the Part, else 0.
      is (Index (the_Draft.Text, LF & Part));

   begin
      make ("ou_pc/s4g_ouo.pc",          "prefix=" & scratch_Folder & LF & "Name: s4g_ouo" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                       & "Cflags: -I${prefix}/ou_oth");
      make ("ou_oth/oth_b1.h",           "typedef struct { OthMissing m; } OthThing;");                                -- Another library: one which declares
      make ("ou_oth/oth_b2.h",           "typedef int OthMissing;" & LF & "typedef struct { OthMissing m; } OthThing;");   -- as much, but uses more,
      make ("ou_oth/oth_c.h",            "#define OTH_BEGIN" & LF & "typedef struct oc_colour OthColour;");
      make ("ou_oth/oth_x.h",            "typedef struct ox_thing OthThing;" & LF & "typedef struct ox_colour OthColour;");

      make ("ou/include/ouw/c/ctypes.h", "typedef int OcInt;");
      make ("ou/include/ouw/w/types.h",  "#include <c/ctypes.h>" & LF & "typedef struct ow_widget OwWidget;");
      make ("ou/include/ouw/w/view.h",   "OTH_BEGIN"                                                           & LF
                                       & "typedef struct ow_view OwView;"                                      & LF
                                       & "OwWidget *ow_view_new (OthThing *thing, OthColour *colour);");
      make ("ou/include/ouw/w/all.h",    "#include <w/types.h>" & LF & "#include <w/view.h>");
      make ("ou/include/ouw/base.h",     "#include <oth_c.h>" & LF & "int base (void);");                     -- One which an includer includes,
      make ("ou/include/ouw/ui.h",       "#include <oth_b1.h>"  & LF
                                       & "#include <oth_b2.h>"  & LF
                                       & "#include <stddef.h>"  & LF     -- which declares none of them,
                                       & "#include <base.h>"    & LF
                                       & "#include <w/all.h>");
      make ("ou/include/ouw/other.h",    "#include <oth_x.h>");          -- and one which does not include it,
      make ("ou/include/ouw/w/tools.h",  "#include <oth_x.h>" & LF & "#include <w/types.h>");     -- nor one which but includes that added for its types.

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("ou_pc"));
      the_Draft := to_Draft ([full ("ou/include/ouw/w/view.h")]);

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (has ("#include <oth_b2.h>      // The others use its OthThing without including it."),
              "the header of the other library which an includer includes should be included, with why ... failed !");
      assert (at_Line ("#include <oth_c.h>") /= 0,                    "and that which one that it includes includes ... failed !");
      assert (Index (the_Draft.Text, "oth_b1.h") = 0,                 "not one after which gcc knows less ... failed !");
      assert (Index (the_Draft.Text, "stddef.h") = 0,                 "nor one after which it knows none ... failed !");
      assert (Index (the_Draft.Text, "oth_x.h")  = 0,                 "nor one which no includer of it reads ... failed !");
      assert (at_Line ("#include <oth_b2.h>") < at_Line ("#include ""w/types.h"""),   "it should be ahead of those of the library ... failed !");
      assert (Index (the_Draft.Text, "%include <oth") = 0,             "swig4ada should not be given it ... failed !");
      assert (Index (the_Draft.Options, "-I" & full ("ou_oth")) /= 0,   "its folder should be given ... failed !");
      assert (has ("#define OTH_BEGIN"),                               "and its macros should be asked of ... failed !");

      make ("ou_pc/s4g_rto.pc",          "prefix=" & scratch_Folder & LF & "Name: s4g_rto" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                       & "Cflags: -I${prefix}/rt_oth");
      make ("rt_oth/rt_dev.h",           "typedef struct rt_dev *RtDev;");                     -- Another library, whose folder pkg-config gives.
      make ("rt/include/rtl/act.h",      "#include <rt_dev.h>" & LF & "typedef int RtKind;");   -- As CUPTI's cupti_activity.h, which gcc stops in
      make ("rt/include/rtl/umb.h",      "#include <rt_dev.h>" & LF & "#include <dep.h>");      -- until given the folder of <rt_dev.h>, of pkg-config.
      make ("rt/include/rtl/dep.h",      "RtKind dep (RtDev d);");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("ou_pc"));
      the_Draft := to_Draft ([full ("rt/include/rtl/dep.h")]);

      if had_Path
      then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
      else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
      end if;

      assert (         Index (the_Draft.Text, "#include ""rtl/act.h""") /= 0
              and then Index (the_Draft.Text, "// The others use its RtKind without including it.") /= 0,
              "the header of the library which gcc stopped in without the folder of the other should be included ... failed !");
      assert (Index (the_Draft.Options, "-I" & full ("rt_oth")) /= 0,
              "with the folder of the other ... failed !");
      assert (Index (the_Draft.Text, "<rt_dev.h>") = 0,
              "but not the header of the other, which it includes ... failed !");
   end Outside_Test;



   procedure Limits_Test
   --
   -- The limits of C which a header tests are defined ahead of the headers, as the headers of
   -- the system which they include define them, as swig4ada does not read those.
   --
   is
      System : constant swig4ada_GUI.Header.Definition_Map := swig4ada_GUI.Compiler.included_Macros (["stdint.h", "limits.h", "float.h"], is_CPP => False, Options => "");
      Text   : unbounded_String;


      function has (Line : in String) return Boolean
      is (Index (Text, LF & Line & LF) /= 0);

      function Comment return Natural
      is (Index (Text, "// swig4ada does not read the system's headers, so these limits of C"));

   begin
      make ("lim/types.h",    "#include <stdint.h>" & LF & "#include <limits.h>" & LF
                            & "#ifndef UINT32_MAX"  & LF & "#error ""no UINT32_MAX"""        & LF & "#endif" & LF     -- As LLVM's DataTypes.h,
                            & "#if INT64_MAX > 0"   & LF & "int big (void);"                 & LF & "#endif" & LF     -- with what its body names,
                            & "#if CHAR_BIT == 8"   & LF & "int bytes (void);"               & LF & "#endif" & LF     -- but not one of limits.i,
                            & "#ifndef SIZE_MAX"    & LF & "#define SIZE_MAX ((size_t) -1)"  & LF & "#endif" & LF     -- nor one which it defines.
                            & "int types (void);");

      Text := to_Draft ([full ("lim/types.h")]).Text;

      assert (Comment /= 0,                                                      "the draft should tell why it defines them ... failed !");
      assert (has (swig4ada_GUI.Module.define_Line (System ("UINT32_MAX"))),     "UINT32_MAX should be defined ... failed !");
      assert (has (swig4ada_GUI.Module.define_Line (System ("INT64_MAX"))),      "INT64_MAX should be defined ... failed !");
      assert (has (swig4ada_GUI.Module.define_Line (System ("__INT64_C"))),      "__INT64_C should be defined ... failed !");
      assert (has ("%include <limits.i>"),                                       "limits.i should be included ... failed !");
      assert (Index (Text, "define CHAR_BIT") = 0,                               "CHAR_BIT should be left to limits.i ... failed !");
      assert (Index (Text, "__CHAR_BIT__") = 0,                                  "nor what its body names ... failed !");
      assert (Index (Text, "define SIZE_MAX") = 0,                               "SIZE_MAX should be left to the header ... failed !");
      assert (Comment < Index (Text, "%include ""types.h"""),                    "they should be ahead of the headers ... failed !");

      make ("lim/lone.h",     "#include <stdio.h>"           & LF                                                              -- As rhash.h, which includes no header
                            & "#if defined (UINTPTR_MAX)"    & LF & "typedef uintptr_t uptr;" & LF & "#endif" & LF             -- which defines it, so neither does
                            & "#ifdef HAVE_STDINT"           & LF & "#include <stdint.h>"      & LF & "#endif" & LF             -- the compiler, but where it is
                            & "#ifdef UINT32_MAX"            & LF & "int u32 (void);"          & LF & "#endif" & LF             -- likely not to,
                            & "int lone (void);");

      Text := to_Draft ([full ("lim/lone.h")]).Text;
      assert (Comment = 0 and then Index (Text, "UINT") = 0,   "none should be defined where the system's headers do not ... failed !");

      make ("lim/flt.h",      "#include <float.h>"                          & LF                                                       -- Those of <float.h> which
                            & "#if !defined (FLT_RADIX) || FLT_RADIX != 2"  & LF & "#error ""not radix 2""" & LF & "#endif" & LF       -- are whole numbers, as
                            & "#ifdef FLT_MAX"                              & LF & "int big (void);"        & LF & "#endif");          -- boost's cstdfloat_types.hpp
                                                                                                                                       -- tests, but not one of a
      Text := to_Draft ([full ("lim/flt.h")]).Text;                                                                                    -- floating type.
      assert (has (swig4ada_GUI.Module.define_Line (System ("FLT_RADIX"))),       "FLT_RADIX should be defined ... failed !");
      assert (has (swig4ada_GUI.Module.define_Line (System ("__FLT_RADIX__"))),   "with what its body names ... failed !");
      assert (Index (Text, "FLT_MAX") = 0,                                        "but not a floating value ... failed !");

      make ("lim/conf.h",     "#define HAVE_STDINT 1");                                                                                         -- But where another
      make ("lim/conf_on.h",  "#include ""conf.h"""          & LF                                                                               -- header defines it,
                            & "#ifdef HAVE_STDINT"           & LF & "#include <stdint.h>"      & LF & "#endif" & LF                             -- they are.
                            & "#ifdef UINT32_MAX"            & LF & "int u32 (void);"          & LF & "#endif");

      Text := to_Draft ([full ("lim/conf_on.h")]).Text;
      assert (has (swig4ada_GUI.Module.define_Line (System ("UINT32_MAX"))),   "an include on a macro which a header defines should count ... failed !");

      make ("lim/own.h",      "#include <stdint.h>" & LF & "#ifndef UINT64_MAX" & LF & "#define UINT64_MAX 0xffffffffffffffffULL" & LF & "#endif" & LF     -- Nor one which
                            & "int own (void);");                                                                                               -- it defines, nor

      Text := to_Draft ([full ("lim/own.h")]).Text;                                                                                             -- what its body
      assert (Comment = 0 and then Index (Text, "__UINT64_C") = 0,   "UINT64_MAX should be left to the header ... failed !");                   -- names.

      make ("lim/u64.h",      "#include <stdint.h>" & LF & "#if UINT64_MAX > 0" & LF & "int u64 (void);" & LF & "#endif");
      make ("lim/u64.i",      "%module u64_c");

      Text := to_Draft (Headers => [full ("lim/u64.h")],
                        Modules => [module_From ("lim/u64.i", "-DUINT64_MAX=1")]).Text;                                                         -- Nor one of the
      assert (Comment = 0 and then Index (Text, "__UINT64_C") = 0,   "UINT64_MAX should be left to the options ... failed !");                  -- options.

      make ("lim/decl.h",     "struct S {" & LF & "#include <stdint.h>" & LF & "};" & LF                                                        -- Nor of an include
                            & "#ifdef UINT32_MAX" & LF & "int u32 (void);" & LF & "#endif");                                                    -- in a declaration,

      Text := to_Draft ([full ("lim/decl.h")]).Text;
      assert (Comment = 0,   "an include in a declaration should not count ... failed !");

      make ("lim/quoted.h",   "#include ""stdint.h""" & LF & "#ifdef UINT32_MAX" & LF & "int u32 (void);" & LF & "#endif");                     -- but of one which is
                                                                                                                                                -- quoted, which the
      Text := to_Draft ([full ("lim/quoted.h")]).Text;                                                                                          -- library has not.
      assert (has (swig4ada_GUI.Module.define_Line (System ("UINT32_MAX"))),   "a quoted include which the library has not should count ... failed !");

      make ("lim/needs.h",    "#include <missing_dependency.h>" & LF & "int needs (void);");                                                    -- Not one of the
      make ("lim/top.h",      "#include <stdint.h>" & LF & "#include <needs.h>" & LF & "#ifdef UINT32_MAX" & LF & "int u32 (void);" & LF & "#endif");     -- library, which

      Text := to_Draft ([full ("lim/top.h")]).Text;                                                                                             -- may not be found
      assert (has (swig4ada_GUI.Module.define_Line (System ("UINT32_MAX"))),   "an include of the library should not be asked of gcc ... failed !");     -- by gcc.

      make ("lim/chr.h",      "#include <limits.h>" & LF & "#if CHAR_MAX == 127" & LF & "int signed_char (void);" & LF & "#endif");     -- Which names 'SCHAR_MAX'
                                                                                                                                       -- of limits.i, which is not
      Text := to_Draft ([full ("lim/chr.h")]).Text;                                                                                   -- included.

      for Each of swig4ada_GUI.Header.with_Bodies (["CHAR_MAX"], System)
      loop
         assert (has (swig4ada_GUI.Module.define_Line (System (Each))),   Each & " should be defined ... failed !");
      end loop;

      assert (System ("CHAR_MAX") = "CHAR_MAX SCHAR_MAX" or else System ("CHAR_MAX") = "CHAR_MAX UCHAR_MAX",   "CHAR_MAX should name another ... failed !");
      assert (Index (Text, "%include <limits.i>") = 0,                                                       "limits.i should not be included ... failed !");

      make ("lim/imp.h",      "#include <stdint.h>" & LF & "#ifdef UINT32_MAX" & LF & "int u32 (void);" & LF & "#endif" & LF & "int imp (void);");
      make ("lim/user.h",     "#include ""imp.h"""  & LF & "int user (void);");

      Text := to_Draft ([full ("lim/user.h")]).Text;
      assert (Index (Text, """imp.h""     // 2 functions") /= 0,   "the comment of imp.h should count 2 functions ... failed !");     -- They count for the comments.

      make ("lim/std.hpp",    "#include <cstdint>"                                    & LF                                      -- Ahead of the standard, which
                            & "#if __cplusplus < 201103L || !defined (UINT32_MAX)"    & LF & "#error ""C++11 is needed"""      -- then clears the '#error'.
                                                                                      & LF & "#endif" & LF
                            & "int std (void);");

      declare
         the_Draft : constant Item := to_Draft ([full ("lim/std.hpp")]);
      begin
         Text := the_Draft.Text;
         assert (Comment /= 0,                                           "UINT32_MAX should be defined in C++ ... failed !");
         assert (Index (the_Draft.Options, "-std=c++11") /= 0,           "C++11 should be chosen ... failed !");
         assert (Index (Text, "__cplusplus") = 0,                        "a name which is not a limit should not be defined ... failed !");
      end;
   end Limits_Test;



   procedure import_Comments_Test
   --
   -- Each '%import' tells, in a comment after it, what an '%include' of its header would bind,
   -- and their comments are in line. A 'const' variable with a value is a constant of C++.
   --
   is
      the_Draft : Item;
   begin
      make ("main.h",      "#include ""many.h""" & LF & "#include ""const_v.h""" & LF & "#define MAIN_H" & LF & "int f (T t, U u);");
      make ("many.h",      "typedef int T;" & LF & "int g (T t);" & LF & "int h (T t);" & LF & "extern T v;" & LF
                         & "#define N 4" & LF & "enum { A };" & LF
                         & "#ifdef _WIN32" & LF & "int w (void);" & LF & "#endif" & LF     -- Which swig4ada does not see,
                         & "#ifdef MAIN_H" & LF & "int m (void);" & LF & "#endif");        -- nor this, as main.h comes after.
      make ("const_v.h",   "typedef int U;" & LF & "const U size = 3;");

      the_Draft := to_Draft ([full ("main.h")]);

      check (Lines (the_Draft),   "%module main_c|%{|#include ""main.h""|%}|"
                                & "%import  ""many.h""        // 2 functions, a variable and 2 constants|"
                                & "%import  ""const_v.h""     // a variable|"
                                & "%include ""main.h""|");
      assert (Index (the_Draft.Text, "which the comment after it counts.") /= 0,
              "the draft should tell what its comments count ... failed !");

      make ("main.hpp",    "#include ""const_v.h""" & LF & "int f (U u);");

      check (Lines (to_Draft ([full ("main.hpp")])),
             "%module main_c|%{|#include ""main.hpp""|%}|%import  ""const_v.h""     // a constant|%include ""main.hpp""|");

      make ("base.h",      "#define BASE_H" & LF & "typedef int B;");
      make ("uses.h",      "#include ""base.h""" & LF & "B use (void);" & LF & "#ifdef BASE_H" & LF & "int seen (void);" & LF & "#endif");
      make ("top.h",       "#include ""uses.h""" & LF & "int top (B b);");

      check (Lines (to_Draft ([full ("top.h")])),     -- Which a header ahead defines.
             "%module top_c|%{|#include ""top.h""|%}|%import  ""base.h""     // nothing|%import  ""uses.h""     // 2 functions|%include ""top.h""|");
   end import_Comments_Test;



   procedure gathered_Headers_Test
   --
   -- Those which a header is there to gather are bound, not imported.
   --
   is
   begin
      make ("all.h",    "#include ""one.h""" & LF & "#include ""two.h""");
      make ("one.h",    "int one (void);");
      make ("two.h",    "int two (void);" & LF & "int too (void);" & LF & "#include ""late.h""");
      make ("late.h",   "int late (void);");

      check (Lines (to_Draft ([full ("all.h")])),
             "%module all_c|%{|#include ""all.h""|%}|%include ""one.h""|%include ""two.h""|%include ""late.h""|%include ""all.h""|");
   end gathered_Headers_Test;



   procedure Folders_Test
   --
   -- The headers are named as they name each other, from the folder which that is done from.
   --
   is
      the_Draft : Item;
   begin
      make ("my lib/zed/core.h",   "#include ""zed/base.h""" & LF & "#include <zed/types.h>" & LF & "int f (void);");
      make ("my lib/zed/base.h",   "int b (void);");
      make ("my lib/zed/types.h",  "typedef int T;");

      the_Draft := to_Draft ([full ("my lib/zed/core.h"), full ("my lib/zed/base.h")]);

      check (to_String (the_Draft.Name),      "zed");     -- That of the folder, where several are chosen in one.
      check (plain_Options (the_Draft),   """-I" & full ("my lib") & '"');
      check (Lines (the_Draft),                 "%module zed_c|%{|#include ""zed/base.h""|#include ""zed/core.h""|%}|"
                                              & "%include ""zed/base.h""|%import  ""zed/types.h""     // nothing|%include ""zed/core.h""|");

      make ("include/foo/bar.h", "int f (void);");
      the_Draft := to_Draft ([full ("include/foo/bar.h")]);

      check (plain_Options (the_Draft),   "-I" & full ("include"));
      check (Lines (the_Draft),               "%module bar_c|%{|#include ""foo/bar.h""|%}|%include ""foo/bar.h""|");

      declare     -- Those which pkg-config gives, for a header which an include of the library names, and which a compiler does not find.
         had_Path  : constant Boolean := ada.Environment_Variables.exists ("PKG_CONFIG_PATH");
         old_Path  : constant String  := (if had_Path then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") else "");
         win_Draft : Item;
         own_Draft : Item;
         use_Draft : Item;
         bs_Draft  : Item;
      begin
         make ("lib_pc/s4g_lib.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_lib" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                    & "Cflags: -I${prefix}/inc/lib-1 -I${prefix}/inc/dep-1");
         make ("lib_pc/s4g_win.pc",   "prefix=" & scratch_Folder & LF & "Name: s4g_win" & LF & "Description: A test." & LF & "Version: 1.0" & LF
                                    & "Cflags: -I${prefix}/inc/win-1");
         make ("inc/lib-1/core.h",       "#include ""more.h""" & LF & "#include <s4g_dep.h>" & LF & "#include <stdio.h>" & LF     -- Not stdio.h, which it finds,
                                       & "int f (void);");
         make ("inc/lib-1/more.h",       "#ifdef _WIN32" & LF & "#include <s4g_win.h>" & LF & "#include <s4g_dep.h>" & LF & "#endif");     -- nor one which is
                                                                                                                                         -- doubtful, though a
                                                                                                                                         -- header beside has it.
         make ("inc/dep-1/s4g_dep.h",    "typedef int D;");
         make ("inc/win-1/s4g_win.h",    "typedef int W;");
         make ("inc/lib-1/conf.h",       "#define S4G_USE_WIN 1");                                                                         -- But one on a macro
         make ("inc/lib-1/win.h",        "#include ""conf.h""" & LF & "#ifdef S4G_USE_WIN" & LF & "#include <s4g_win.h>" & LF & "#endif"   -- which another
                                       & LF & "int w (void);");                                                                          -- header defines is.
         make ("inc/lib-1/compat/s4g_dep.h",   "#include <s4g_dep.h>" & LF & "typedef D E;");     -- Not the header itself, which includes
         make ("inc/lib-1/wrap.h",             "#include ""compat/s4g_dep.h""" & LF & "int g (E e);");     -- another of its name.
         make ("sg/include/sg/x/u.h",                  "G u (void);");                                                  -- So for one
         make ("sg/include/sg/main/m.h",               "#include ""compat/s4g_dep.h""" & LF & "typedef struct G { E e; } G;");     -- which gcc
         make ("sg/include/sg/main/compat/s4g_dep.h",  "#include <s4g_dep.h>" & LF & "typedef D E;");                 -- stops at.
         make ("bs/lib/utils/defs.h",      "#define LIB_FMT(a, b)" & LF & "#include <string.h>");                                  -- Not one beside the
         make ("bs/lib/utils/string.h",    "#include <lib/utils/defs.h>" & LF & "LIB_FMT (1, 2) int lf (const char *f, ...);");     -- includer by brackets,
         make ("bs/lib/ctl.h",             "#include <lib/utils/defs.h>" & LF & "#include <lib/utils/string.h>" & LF & "int c ();");     -- which gcc finds.

         ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("lib_pc"));     -- Not the folder of the pkg_Config tests, which may be made within the second.
         the_Draft := to_Draft ([full ("inc/lib-1/core.h")]);
         win_Draft := to_Draft ([full ("inc/lib-1/win.h")]);
         own_Draft := to_Draft ([full ("inc/lib-1/wrap.h")]);
         use_Draft := to_Draft ([full ("sg/include/sg/x/u.h")]);
         bs_Draft  := to_Draft ([full ("bs/lib/ctl.h")]);

         if had_Path
         then   ada.Environment_Variables.set   ("PKG_CONFIG_PATH", old_Path);
         else   ada.Environment_Variables.clear ("PKG_CONFIG_PATH");
         end if;

         check (plain_Options (the_Draft),   "-I" & full ("inc/lib-1") & " -I" & full ("inc/dep-1"));
         check (Lines (the_Draft),               "%module core_c|%{|#include ""core.h""|%}|%import  ""more.h""     // nothing|%include ""core.h""|");
         check (plain_Options (win_Draft),   "-I" & full ("inc/lib-1") & " -I" & full ("inc/win-1"));
         check (plain_Options (own_Draft),   "-I" & full ("inc/lib-1") & " -I" & full ("inc/dep-1"));
         check (Lines (own_Draft),               "%module wrap_c|%{|#include ""wrap.h""|%}|%import  ""compat/s4g_dep.h""     // nothing|%include ""wrap.h""|");
         check (plain_Options (use_Draft),   "-I" & full ("sg/include") & " -I" & full ("inc/lib-1") & " -I" & full ("inc/dep-1"));
         check (Lines (use_Draft),               "%module u_c|%{|#include ""sg/main/m.h""     // The others use its G without including it.|"
                                               & "#include ""sg/x/u.h""|%}|%import  ""sg/main/compat/s4g_dep.h""     // nothing|"
                                               & "%include ""sg/main/m.h""|%include ""sg/x/u.h""|");
         check (Lines (bs_Draft),                "%module ctl_c|%{|#include ""lib/ctl.h""|%}|%import  ""lib/utils/defs.h""       // nothing|"
                                               & "%import  ""lib/utils/string.h""     // a function|%include ""lib/ctl.h""|");
      end;
   end Folders_Test;



   subtype Path_Range is Positive range 1 .. 2;

   type Flags  is array (Path_Range) of Boolean;
   type Values is array (Path_Range) of unbounded_String;

   type Paths is
      record
         had_Paths : Flags;
         old_Paths : Values;
      end record;

   path_Names : constant Values := [to_unbounded_String ("PKG_CONFIG_PATH"), to_unbounded_String ("LIBRARY_PATH")];


   function saved_Paths return Paths
   --
   -- Those of pkg-config and of the linker, which a test sets to its own folders.
   --
   is
   begin
      return Result : Paths
      do
         for Each in path_Names'Range
         loop
            declare
               Name : constant String := to_String (path_Names (Each));
            begin
               Result.had_Paths (Each) := ada.Environment_Variables.exists (Name);
               Result.old_Paths (Each) := to_unbounded_String (if Result.had_Paths (Each) then ada.Environment_Variables.Value (Name) else "");
            end;
         end loop;
      end return;
   end saved_Paths;



   procedure restore (Saved : in Paths)
   is
   begin
      for Each in path_Names'Range
      loop
         declare
            Name : constant String := to_String (path_Names (Each));
         begin
            if Saved.had_Paths (Each)
            then   ada.Environment_Variables.set   (Name, to_String (Saved.old_Paths (Each)));
            else   ada.Environment_Variables.clear (Name);
            end if;
         end;
      end loop;
   end restore;



   procedure build (Name : in String;   Text      : in String;
                                         Folder    : in String := "lib";
                                         Extension : in String := "c";
                                         Linked    : in String := "")
   --
   -- Makes the shared library of the Name, of the Text, by gcc, in the Folder of lb, of C, or
   -- of C++ where the Extension is 'cpp', linked with the library of the Linked name of that
   -- folder, if any, so that it needs it.
   --
   is
      use GNAT.OS_Lib;

      Program   : GNAT.OS_Lib.String_Access := Locate_Exec_On_Path ("gcc");
      Arguments : Argument_List             := (if Linked = ""
                                                then Argument_List'[new String'("-shared"), new String'("-fPIC"), new String'("-o"), new String'(full ("lb/" & Folder & "/lib" & Name & ".so")),
                                                      new String'(full ("lb/src/" & Name & "." & Extension))]
                                                else Argument_List'[new String'("-shared"), new String'("-fPIC"), new String'("-o"), new String'(full ("lb/" & Folder & "/lib" & Name & ".so")),
                                                      new String'(full ("lb/src/" & Name & "." & Extension)),
                                                      new String'("-L" & full ("lb/" & Folder)), new String'("-l" & Linked)]);
      Success   : Boolean                   := False;
   begin
      make ("lb/src/" & Name & "." & Extension, Text);
      make ("lb/" & Folder & "/.made",  "");     -- The folder.

      if Program /= null
      then
         Spawn (Program.all, Arguments, Success);
      end if;

      free (Program);

      for Each of Arguments
      loop
         free (Each);
      end loop;

      assert (Success,   "gcc should make lib" & Name & ".so ... failed !");
   end build;



   procedure make_Package (Name : in String;   Lines : in String)
   --
   -- Makes the file of a package in the folder lb_pc, whose prefix is lb.
   --
   is
   begin
      make ("lb_pc/" & Name & ".pc",   "prefix=" & full ("lb") & LF & "Name: " & Name & LF & "Description: A test." & LF & "Version: 1.0" & LF & Lines);
   end make_Package;



   procedure needed_Folders_Test
   --
   -- Of several packages whose folders have a header which the headers include, as Qt 5's and
   -- Qt 6's of <QObject>, the folders of that whose library the library of the headers needs,
   -- as KDE's libKF5FileMetaData does libQt5Core, as it gives no package which would require it;
   -- of libraries which export as many, as libKF5FileMetaData and libKF6FileMetaData, that
   -- whose name has the numbers of the headers' folders. The draft is linked with that library
   -- too, of those which export as many alike, and with that package's libraries.
   --
   is
      Saved : constant Paths := saved_Paths;


      function Options_of (Header : in String) return String
      is (to_String (to_Draft ([full (Header)]).Options));

      function Libraries_of (Header : in String) return String
      is (to_String (to_Draft ([full (Header)]).Libraries));

   begin
      build ("s4gnq5",    "int nq5_f (void) { return 5; }");
      build ("s4gnq6",    "int nq6_f (void) { return 6; }");
      build ("s4gnkf5",   "int nkde_count (void) { return 1; }",   Linked => "s4gnq5");
      build ("s4gnkf6",   "int nkde_count (void) { return 1; }",   Linked => "s4gnq6");

      make_Package ("s4gnq5",   "Cflags: -I${prefix}/nq5" & LF & "Libs: -L${prefix}/lib -ls4gnq5");
      make_Package ("s4gnq6",   "Cflags: -I${prefix}/nq6" & LF & "Libs: -L${prefix}/lib -ls4gnq6");

      make ("lb/nq5/NObj.h",                 "struct nobj { int v5; };");
      make ("lb/nq6/NObj.h",                 "struct nobj { int v6; };");
      make ("lb/include/NKF6/nkde/thing.h",  "#include <NObj.h>" & LF & "int nkde_count (void);");
      make ("lb/include/NKF5/nkde/thing.h",  "#include <NObj.h>" & LF & "int nkde_count (void);");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("lb_pc"));
      ada.Environment_Variables.set ("LIBRARY_PATH",    full ("lb/lib"));

      declare
         of_6      : constant String := Options_of   ("lb/include/NKF6/nkde/thing.h");
         of_5      : constant String := Options_of   ("lb/include/NKF5/nkde/thing.h");
         linked_6  : constant String := Libraries_of ("lb/include/NKF6/nkde/thing.h");
         linked_5  : constant String := Libraries_of ("lb/include/NKF5/nkde/thing.h");
      begin
         restore (Saved);

         check (linked_6,   "-ls4gnkf6 -ls4gnq6");     -- Of the library of the headers' number, with the package which it needs,
         check (linked_5,   "-ls4gnkf5 -ls4gnq5");     -- as the headers use what that has.

         assert (ada.Strings.fixed.Index (of_6, "-I" & full ("lb/nq6")) /= 0,   "the folder of the package whose library is needed should be given ... failed !");
         assert (ada.Strings.fixed.Index (of_6, "-I" & full ("lb/nq5"))  = 0,   "and not the other's ... failed !");
         assert (ada.Strings.fixed.Index (of_5, "-I" & full ("lb/nq5")) /= 0,   "that of the library of the headers' number ... failed !");
         assert (ada.Strings.fixed.Index (of_5, "-I" & full ("lb/nq6"))  = 0,   "not of another ... failed !");
      end;

   exception
      when others =>
         restore (Saved);
         raise;
   end needed_Folders_Test;



   procedure Libraries_Test
   --
   -- Those to link the binding with are of the package, or the library, which exports the most
   -- of what the chosen headers declare, of those whose folders have them, or whose names are
   -- theirs. Of several which have that library, the package with the fewest others. Then
   -- those of what the other headers which the draft binds declare, which the first lack. Where
   -- no name leads to one, of the libraries of the folders in which the linker looks.
   --
   is
      Saved : constant Paths := saved_Paths;


      procedure restore
      is
      begin
         restore (Saved);
      end restore;


      function Libraries_of (Header : in String;   only_Chosen : in Boolean := False) return String
      is (to_String (to_Draft ([full (Header)], only_Chosen => only_Chosen).Libraries));


   begin
      build ("s4gzorb",         "int zorb_open (void) { return 1; }");
      build ("s4gzorb_extra",   "int zorb_extra (void) { return 2; }");
      build ("s4gqux",          "int qux_f (void) { return 3; }");
      build ("s4gwrong",        "int other_f (void) { return 4; }");
      build ("s4gpk",           "int pk_f (void) { return 5; }");
      build ("s4gplain",        "int plain_f (void) { return 6; }");
      build ("s4gfar",          "int far_f (void) { return 7; }", Folder => "far");
      build ("s4gpriv",         "int priv_f (void) { return 8; }");
      build ("s4gcommon",       "int common_f (void) { return 9; }");
      build ("s4gmore",         "int more_f (void) { return 10; }", Folder => "far");
      build ("s4gmacro",        "int macro_f (void) { return 11; }");
      build ("s4gpres",         "int pres_f (void) { return 12; }");
      build ("s4gsync",         "int sync_f (void) { return 13; }");
      build ("s4gadwl",         "int adwl_f (void) { return 14; }");

      make_Package ("s4gzorb",         "Cflags: -I${prefix}/include/zorb-1" & LF & "Libs: -L${prefix}/lib -ls4gzorb");
      make_Package ("s4gzorb_extra",   "Requires: s4gzorb" & LF & "Cflags: -I${prefix}/include/zorb-1" & LF & "Libs: -L${prefix}/lib -ls4gzorb_extra");
      make_Package ("libs4gqux",       "Libs: -L${prefix}/lib -ls4gqux");
      make_Package ("s4gwrong",        "Libs: -L${prefix}/lib -ls4gwrong");
      make_Package ("s4gpk",           "Libs: -L${prefix}/lib -ls4gpk -ls4gzorb");
      make_Package ("s4gfar",          "Libs: -L${prefix}/far -ls4gfar");
      make_Package ("s4gfarall",       "Cflags: -I${prefix}/s4gfarg" & LF & "Libs: -L${prefix}/lib/../far -ls4gfar -ls4gzorb");
      make_Package ("s4gmore",         "Libs: -L${prefix}/far -ls4gmore");
      make_Package ("s4gpres",         "Requires.private: s4gxsync" & LF & "Cflags: -I${prefix}/s4gpresx" & LF & "Libs: -L${prefix}/lib -ls4gpres");
      make_Package ("s4gxsync",        "Libs: -L${prefix}/lib -ls4gsync");
      make_Package ("s4gpriv",         "Requires.private: s4gzorb" & LF & "Cflags: -I${prefix}/include/zorb-1" & LF & "Libs: -L${prefix}/lib -ls4gpriv");
      make_Package ("s4g-adwl",        "Libs: -L${prefix}/lib -ls4gadwl -ls4gzorb");

      make ("lb/include/zorb-1/s4gzorb.h",   "struct zorb { int a; };" & LF & "int zorb_open (void);");     -- So that a draft binds it.
      make ("lb/include/zorb-1/s4gextra.h",  "int zorb_extra (void);");
      make ("lb/include/zorb-1/s4gall.h",    "#include ""s4gzorb.h""");
      make ("lb/q/s4gqux/s4gqux.h",          "int qux_f (void);");
      make ("lb/w/s4gwrong.h",               "int wrong_f (void);");
      make ("lb/p/s4gplain.h",               "int plain_f (void);");
      make ("lb/k/s4gpk.h",                  "int pk_f (void);");
      make ("lb/f/s4gfar.h",                 "int far_f (void);");
      make ("lb/s4gfarg/s4gfar.h",           "int far_f (void);");
      make ("lb/s4gfarb/s4gfar.h",           "#include ""s4gmore/more.h""" & LF & "int far_f (void);");
      make ("lb/s4gfarb/s4gmore/more.h",     "struct more { int a; };" & LF & "int more_f (void);");
      make ("lb/m/s4gmacro.h",               "#define S4G_API(Name) int Name (void)" & LF & "S4G_API (macro_f);");
      make ("lb/s4gpresx/s4gpres.h",         "#include ""sub/pressync.h""" & LF & "int pres_f (void);");
      make ("lb/s4gpresx/sub/pressync.h",    "struct pressync { int a; };" & LF & "int sync_f (void);");
      make ("lb/include/zorb-1/s4gpriv.h",   "#include ""s4gzorb.h""" & LF & "int priv_f (void);");
      make ("lb/include/zorb-1/s4gtwo.h",    "#include ""s4gcommon/common.h""" & LF & "int zorb_open (void);");
      make ("lb/include/zorb-1/s4gcommon/common.h",
                                             "struct common { int a; };" & LF & "int common_f (void);");
      make ("lb/n/s4gnone.h",                "int none_f (void);");
      make ("lb/a/s4gadwl.h",                "int adwl_f (void);");

      -- That of a name is then that of a package, which pkg-config gives without its '-L'.
      --
      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("lb_pc"));
      ada.Environment_Variables.set ("LIBRARY_PATH",    full ("lb/lib"));
      check (Libraries_of ("lb/include/zorb-1/s4gzorb.h"),    "-ls4gzorb");                         -- Of the package whose folder has it, of the fewest,
      check (Libraries_of ("lb/include/zorb-1/s4gextra.h"),   "-ls4gzorb_extra -ls4gzorb");         -- which have the library which exports it,
      check (Libraries_of ("lb/include/zorb-1/s4gall.h"),     "-ls4gzorb");                         -- of those which a header gathers,
      check (Libraries_of ("lb/q/s4gqux/s4gqux.h"),           "-ls4gqux");                          -- of a package of its name,
      check (Libraries_of ("lb/f/s4gfar.h"),                  "-L" & full ("lb/far") & " -ls4gfar");
      check (Libraries_of ("lb/s4gfarg/s4gfar.h"),            "-L" & full ("lb/far") & " -ls4gfar");     -- A file by its full name.
      check (Libraries_of ("lb/m/s4gmacro.h"),                "-ls4gmacro");                        -- Of a word, which a macro declares,
      check (Libraries_of ("lb/w/s4gwrong.h"),                "");                                  -- not where that does not export it,
      check (Libraries_of ("lb/p/s4gplain.h"),                "-ls4gplain");                        -- else of a library of its name,
      check (Libraries_of ("lb/k/s4gpk.h"),                   "-ls4gpk -ls4gzorb");                 -- but a package first,
      check (Libraries_of ("lb/a/s4gadwl.h"),                 "-ls4gadwl -ls4gzorb");               -- as one which gives it, of no name of the header.
      check (Libraries_of ("lb/n/s4gnone.h"),                 "");

      -- Then those of what the other headers declare: of the package which another requires only
      -- for its own library, and of a library which has no package, by the name of a folder,
      -- and of a package of no name which they have, which that of the first requires.
      --
      check (Libraries_of ("lb/include/zorb-1/s4gpriv.h"),    "-ls4gpriv -ls4gzorb");
      check (Libraries_of ("lb/include/zorb-1/s4gtwo.h"),     "-ls4gzorb -ls4gcommon");

      -- Where the functions of the chosen headers alone are bound, those of C which are
      -- imported need no library, but those of C++ which define a structure do, as an %import
      -- binds the functions of its classes, whose code may call the library's.
      --
      make ("lb/include/zorb-1/s4gtwo.hpp",                "#include ""s4gcommon/common.hpp""" & LF & "int zorb_open (void);");
      make ("lb/include/zorb-1/s4gcommon/common.hpp",      "int common_f (void);" & LF & "class common_c { public: int get () { return common_f (); } };");
      check (Libraries_of ("lb/include/zorb-1/s4gtwo.h",   only_Chosen => True),   "-ls4gzorb");
      check (Libraries_of ("lb/include/zorb-1/s4gtwo.hpp", only_Chosen => True),   "-ls4gzorb -ls4gcommon");
      check (Libraries_of ("lb/s4gfarb/s4gfar.h"),            "-L" & full ("lb/far") & " -ls4gfar -ls4gmore");     -- Each given once.
      check (Libraries_of ("lb/s4gpresx/s4gpres.h"),          "-ls4gpres -ls4gsync");     -- Of a package which only that of the first requires.

      build ("s4ghide",   "int hide_dump (const char *f) { return 14; }" & LF & "int hide_other (int x) { return x; }");
      make  ("lb/h/s4ghide.h",   "int hide_dump (const char *f);" & LF & "int hide_init (int x);"      & LF & "int hide_other (int x);" & LF
                               & "#define hide_dump(x)"         & LF & "#define hide_init(x) hide_other (x)");

      declare
         Text : constant String := to_String (to_Draft ([full ("lb/h/s4ghide.h")]).Text);
      begin
         assert (ada.Strings.fixed.Index (Text, "#undef hide_dump") /= 0,   "a function which a macro of its name hides, which the library exports, should be undefined ... failed !");
         assert (ada.Strings.fixed.Index (Text, "#undef hide_init") =  0,   "but not one which it does not, as its macro may call another ... failed !");
      end;

      -- Where the name of no package nor library leads to one, of the libraries of the folders
      -- in which the linker looks and of those within them, that which exports the most of the
      -- functions and variables which the chosen headers declare, but those of the C library,
      -- where it exports half of them at least, and more than the C library does. Of several,
      -- one of a folder of a name of the headers, then the nearest by name, then one of a
      -- folder in which the linker looks.
      --
      build ("s4gidx",   "int idx_alpha (void) { return 15; }" & LF & "int idx_beta (void) { return 16; }" & LF & "int idx_gamma (void) { return 17; }");
      build ("s4gsub",   "int sub_f (void) { return 18; }",  Folder => "lib/s4gv2");
      build ("s4gsub",   "int sub_f (void) { return 18; }",  Folder => "lib/s4gv3");
      build ("s4gsub",   "int sub_other (void) { return 18; }");     -- One of its name which the linker finds first.
      build ("s4gln",    "int ln_f (void) { return 19; }");
      build ("s4gl",     "int ln_f (void) { return 19; }",   Folder => "lib/zz");
      build ("s4gnr_lib_long", "int nr_f (void) { return 20; }");
      build ("s4gxnr",   "int nr_f (void) { return 20; }");
      build ("s4gpkl",   "int pkl_f (void) { return 21; }",  Folder => "far2");
      build ("s4gshort", "int sh_f (void) { return 22; }");
      build ("s4gshortlonger", "int sh_f (void) { return 22; }");

      make_Package ("s4gunrelated", "Libs: -L${prefix}/far2 -ls4gpkl");

      make ("lb/y1/s4gunnamed.h",   "int idx_alpha (void);" & LF & "int idx_beta (void);");
      make ("lb/y1/s4gpartial.h",   "int idx_alpha (void);" & LF & "int y_none_1 (void);" & LF & "int y_none_2 (void);");
      make ("lb/y1/s4gwithc.h",     "int puts (const char *s);"  & LF & "int putchar (int c);"  & LF & "int idx_alpha (void);" & LF & "int idx_beta (void);"
                                  & LF & "int idx_gamma (void);" & LF & "int y_none_1 (void);"  & LF & "int y_none_2 (void);");
      make ("lb/y1/s4gmostc.h",     "int puts (const char *s);"  & LF & "int putchar (int c);"  & LF & "int idx_alpha (void);");
      make ("lb/s4gv3/s4gsubapi.h", "int sub_f (void);");
      make ("lb/y1/s4gq.h",         "int ln_f (void);");
      make ("lb/y1/s4gnr_cascade.h", "int nr_f (void);");
      make ("lb/y1/s4gzz.h",        "int pkl_f (void);");
      make ("lb/y1/zq_api.h",       "int sh_f (void);");
      make ("lb/w/s4gwrong2.h",     "int idx_alpha (void);");

      check (Libraries_of ("lb/y1/s4gunnamed.h"),     "-ls4gidx");
      check (Libraries_of ("lb/y1/s4gpartial.h"),     "");                                         -- Not where it exports less than half,
      check (Libraries_of ("lb/y1/s4gwithc.h"),       "-ls4gidx");                                 -- of what the C library does not,
      check (Libraries_of ("lb/y1/s4gmostc.h"),       "");                                         -- nor where the C library exports more.
      check (Libraries_of ("lb/s4gv3/s4gsubapi.h"),   "-L" & full ("lb/lib/s4gv3") & " -ls4gsub");     -- Its folder, which the linker does not look in.
      check (Libraries_of ("lb/y1/s4gq.h"),           "-ls4gln");
      check (Libraries_of ("lb/y1/s4gnr_cascade.h"),  "-ls4gnr_lib_long");
      check (Libraries_of ("lb/y1/s4gzz.h"),          "-L" & full ("lb/far2") & " -ls4gpkl");     -- Of a folder which a package gives.
      check (Libraries_of ("lb/y1/zq_api.h"),         "-ls4gshort");
      check (Libraries_of ("lb/w/s4gwrong2.h"),       "-ls4gidx");                                 -- Where that of its name exports none of it.

      build ("s4glate",  "int late_f (void) { return 23; }");     -- Read again, as it changes the folder.
      make  ("lb/y1/zlater.h",      "int late_f (void);");
      check (Libraries_of ("lb/y1/zlater.h"),         "-ls4glate");

      -- Those of the others which the draft binds alike, where the first were so found. Not of
      -- what a header defines, as an inline function, but of a function which has the name of a
      -- structure which it defines.
      --
      build ("s4gtopl",  "int top_f (void) { return 24; }");
      build ("s4gbasel", "int base_f (void) { return 25; }");
      build ("s4ginlib", "int inl_f (void) { return 26; }");
      build ("s4gtagl",  "struct tg_f { int a; };" & LF & "int tg_f (struct tg_f *x) { return x->a; }");

      make ("lb/y2/s4gtop.h",       "#include ""s4gbase.h""" & LF & "int top_f (void);");
      make ("lb/y2/s4gbase.h",      "struct base { int a; };" & LF & "int base_f (void);");
      make ("lb/y2/s4ginl.h",       "int inl_f (void);" & LF & "static inline int inl_a (void) { return 1; }" & LF & "static inline int inl_b (void) { return 2; }");
      make ("lb/y2/s4gtag.h",       "struct tg_f { int a; };" & LF & "int tg_f (struct tg_f *x);");

      check (Libraries_of ("lb/y2/s4gtop.h"),         "-ls4gtopl -ls4gbasel");
      check (Libraries_of ("lb/y2/s4ginl.h"),         "-ls4ginlib");
      check (Libraries_of ("lb/y2/s4gtag.h"),         "-ls4gtagl");

      restore;

   exception
      when others =>
         restore;
         raise;
   end Libraries_Test;



   procedure library_Includes_Test
   --
   -- An include which a compiler does not find, but which a folder from that of the header
   -- which has it up to its root has, as curl's lib has the "curl_setup.h" of lib/vtls/vtls.h,
   -- is followed from that folder, which the options give; and one which a compiler finds only
   -- in its own folders, where a folder above the root of its header has it, below which the
   -- header is, as TensorFlow's copy of pybind11 has the <pybind11/pytypes.h> of its
   -- detail/internals.h, of which /usr/include has another version, or where the root has a
   -- folder named 'include' which has it, as grpc's has the <grpc/support/port_platform.h> of
   -- its src/core/util/sync.h, of which /usr/include has another version. One which nothing else
   -- finds, where a folder of the tree has it, as TensorFlow's xla headers include
   -- <highwayhash/arch_specific.h>, of its external/highwayhash, is not followed, as another
   -- library's, but the options give the folder.
   --
   is
      the_Draft : Item;
   begin
      make ("li/include/cu/lib/vtls/v.h",   "#include ""setup.h""" & LF & "#include ""oth.h""" & LF & "S v (void);");
      make ("li/include/cu/lib/setup.h",    "typedef struct S { int s; } S;");
      make ("li/include/cu/setup.h",        "typedef struct S { long s; } S;");     -- Not one farther up,
      make ("li/include/cu/oth.h",          "typedef struct O { int o; } O;");      -- but one above the folder found for another.

      the_Draft := to_Draft ([full ("li/include/cu/lib/vtls/v.h")]);

      check (plain_Options (the_Draft),   "-I" & full ("li/include/cu/lib") & " -I" & full ("li/include/cu"));
      check (Lines (the_Draft),               "%module v_c|%{|#include ""vtls/v.h""|%}|%include ""setup.h""|%include ""oth.h""|%include ""vtls/v.h""|");

      make ("li/include/php/ext/x/a.h",      "#include ""zend.h""" & LF & "int a (void);");     -- Nor one elsewhere in the tree, which may
      make ("li/include/php/Zend/zend.h",   "typedef struct Z { int z; } Z;");                  -- be of another library, though the options
      make ("li/include/tf/x/e.h",          "#include ""hw.h""" & LF & "int e (void);");        -- give its folder, where nothing else finds it,
      make ("li/include/tf/external/hw/hw.h", "typedef struct H { int h; } H;");                -- but one of a folder of the top of the tree,

      the_Draft := to_Draft ([full ("li/include/php/ext/x/a.h")]);                              -- as php's Zend, whose build gives an '-I' of each.
      check (plain_Options (the_Draft),   "-I" & full ("li/include/php/Zend") & " -I" & full ("li/include"));
      check (Lines (the_Draft),               "%module a_c|%{|#include ""php/ext/x/a.h""|%}|%include ""zend.h""|%include ""php/ext/x/a.h""|");

      the_Draft := to_Draft ([full ("li/include/tf/x/e.h")]);
      check (plain_Options (the_Draft),   "-I" & full ("li/include") & " -I" & full ("li/include/tf/external/hw"));
      check (Lines (the_Draft),               "%module e_c|%{|#include ""tf/x/e.h""|%}|%include ""tf/x/e.h""|");

      make ("li/include/pq/ext/y/u.h",      "M u (void);");                                                -- So is one which gcc stops at, as it is
      make ("li/include/pq/main/m.h",       "#include ""z.h""" & LF & "typedef struct M { Z z; } M;");     -- asked of the names which a header uses
      make ("li/include/pq/Zend/z.h",       "typedef struct Z { int z; } Z;");                             -- without including them, as php_pdo.h

      the_Draft := to_Draft ([full ("li/include/pq/ext/y/u.h")]);     -- uses those of main/php.h, which includes "zend.h".
      check (Lines (the_Draft),           "%module u_c|%{|#include ""pq/main/m.h""     // The others use its M without including it.|"
                                        & "#include ""pq/ext/y/u.h""|%}|%include ""z.h""|%include ""pq/main/m.h""|%include ""pq/ext/y/u.h""|");
      check (plain_Options (the_Draft),   "-I" & full ("li/include/pq/Zend") & " -I" & full ("li/include"));

      make ("li/include/tw/x/b.h",          "#include <dep/d.h>" & LF & "int b (void);");     -- The nearest folder which has it,
      make ("li/include/tw/one/dep/d.h",    "int d1;");
      make ("li/include/tw/x/in/dep/d.h",   "int d2;");

      the_Draft := to_Draft ([full ("li/include/tw/x/b.h")]);
      check (plain_Options (the_Draft),   "-I" & full ("li/include") & " -I" & full ("li/include/tw/x/in"));

      make ("li/include/tv/x/c.h",          "#include <dep/d.h>" & LF & "int c (void);");     -- and none where two are as near.
      make ("li/include/tv/one/dep/d.h",    "int d1;");
      make ("li/include/tv/two/dep/d.h",    "int d2;");

      the_Draft := to_Draft ([full ("li/include/tv/x/c.h")]);
      check (plain_Options (the_Draft),   "-I" & full ("li/include"));

      make ("li/include/am/x/a.h",          "#include <stdio.h>" & LF                                       -- Nor one which a compiler finds,
                                          & "#ifdef OPT" & LF & "#include ""opt.h""" & LF & "#endif" & LF     -- nor one which is doubtful.
                                          & "int a (void);");
      make ("li/include/am/stdio.h",        "int s;");
      make ("li/include/am/opt.h",          "int o;");

      the_Draft := to_Draft ([full ("li/include/am/x/a.h")]);
      check (plain_Options (the_Draft),   "-I" & full ("li/include"));
      check (Lines (the_Draft),               "%module a_c|%{|#include ""am/x/a.h""|%}|%include ""am/x/a.h""|");

      make ("lb/include/sys/top.h",         "#include ""sub/part.h""" & LF & "int top (void);");     -- But one which a compiler finds only in its
      make ("lb/include/sys/sub/part.h",    "#include <sys/types.h>"  & LF & "T part (void);");      -- own folders, where a folder above the root
      make ("lb/include/sys/types.h",       "typedef struct T { int t; } T;");                        -- has it, below which its header is.
      make ("lb/include/other/top.h",       "#include ""in/part.h""" & LF & "int other (void);");     -- Not where its header is not below
      make ("lb/include/other/in/part.h",   "#include <sys/types.h>" & LF & "T in_part (void);");     -- the first folder of the name there.

      the_Draft := to_Draft ([full ("lb/include/sys/top.h")]);
      check (plain_Options (the_Draft),   "-I" & full ("lb/include/sys") & " -I" & full ("lb/include"));
      check (Lines (the_Draft),               "%module top_c|%{|#include ""top.h""|%}|%include ""types.h""|%import  ""sub/part.h""     // a function|%include ""top.h""|");

      the_Draft := to_Draft ([full ("lb/include/other/top.h")]);
      check (plain_Options (the_Draft),   "-I" & full ("lb/include/other"));

      make ("lc/include/gr/src/util/s.h",       "#include ""src/util/t.h""" & LF & "#include <sys/types.h>" & LF & "T s (void);");     -- So is one where
      make ("lc/include/gr/src/util/t.h",       "int t;");                                                                           -- the root has a
      make ("lc/include/gr/include/sys/types.h", "typedef struct T { int t; } T;");                                                  -- folder 'include'
      make ("lc/include/gx/src/util/s.h",       "#include ""src/util/t.h""" & LF & "#include <sys/types.h>" & LF & "T s (void);");     -- which has it, as
      make ("lc/include/gx/src/util/t.h",       "int t;");                                                                           -- grpc's of its
      make ("lc/include/gx/inc/sys/types.h",    "typedef struct T { int t; } T;");                                                   -- public headers.

      the_Draft := to_Draft ([full ("lc/include/gr/src/util/s.h")]);
      check (plain_Options (the_Draft),   "-I" & full ("lc/include/gr") & " -I" & full ("lc/include/gr/include"));
      check (Lines (the_Draft),               "%module s_c|%{|#include ""src/util/s.h""|%}|%import  ""src/util/t.h""     // a variable|"
                                            & "%include ""sys/types.h""|%include ""src/util/s.h""|");

      the_Draft := to_Draft ([full ("lc/include/gx/src/util/s.h")]);
      check (plain_Options (the_Draft),   "-I" & full ("lc/include/gx"));
   end library_Includes_Test;



   procedure library_Files_Test
   is
      the_Draft : Item;
   begin
      make ("foo.hpp",   "#include <string>" & LF & "#if UINT_MAX > 65535" & LF & "#endif" & LF
                       & "class Foo { off_t f (FILE *f, std::string s, std::vector<int> v, std::ostream &o); };");
      the_Draft := to_Draft ([full ("foo.hpp")]);

      check (plain_Options (the_Draft),   "-c++ -I" & scratch_Folder);
      check (Lines (the_Draft),                 "%module foo_c|%{|#include ""foo.hpp""|%}|"
                                              & "%include <file.i>|%include <limits.i>|%include <sys_types.i>|"
                                              & "%include <std_iostream.i>|%include <std_string.i>|%include <std_vector.i>|"
                                              & "%include ""foo.hpp""|");
      assert (Index (the_Draft.Text, "%template (") /= 0,   "there should be advice on templates ... failed !");

      -- A type of <stdint.h> which swig4ada does not know of itself, but not one of a fixed width,
      -- which it does.
      --
      make ("least.h",   "#include <stdint.h>" & LF & "uint_least32_t line (int32_t i);");
      make ("fixed.h",   "#include <stdint.h>" & LF & "uint32_t line (int32_t i);");

      check (Lines (to_Draft ([full ("least.h")])),   "%module least_c|%{|#include ""least.h""|%}|%include <stdint.i>|%include ""least.h""|");
      check (Lines (to_Draft ([full ("fixed.h")])),   "%module fixed_c|%{|#include ""fixed.h""|%}|%include ""fixed.h""|");

      -- A type of <sys/socket.h> which sys_socket.i declares, as by the body of a macro, as
      -- c-ares's ares_build.h names it.
      --
      make ("sock.h",    "#include <sys/socket.h>" & LF & "#define SOCK_LEN socklen_t" & LF & "typedef SOCK_LEN sock_len;" & LF
                       & "int peer (int s, ssize_t n, sock_len *l);");

      check (Lines (to_Draft ([full ("sock.h")])),   "%module sock_c|%{|#include ""sock.h""|%}|%include <sys_types.i>|%include <sys_socket.i>|%include ""sock.h""|");
   end library_Files_Test;



   procedure Macros_Test
   --
   -- A macro which is defined as nothing after its first use must be defined ahead of it.
   --
   is
   begin
      make ("foo.h",     "#define FOO_API" & LF & "#include ""parts.h""" & LF & "#define FOO_LATER" & LF & "FOO_LATER int f (void);");
      make ("parts.h",   "#ifdef FOO_LATER" & LF & "#endif" & LF & "FOO_API int p (void) __attribute__((pure));");
      make ("too.h",     "#define FOO_API");

      check (Lines (to_Draft ([full ("foo.h"), full ("too.h")])),
               "%module foo_c|%{|#include ""foo.h""|#include ""too.h""|%}|#define FOO_API|"     -- Not '__attribute__', which swig4ada reads.
             & "%import  ""parts.h""     // a function|%include ""foo.h""|%include ""too.h""|");

      make ("cfg.h",     "#include ""cfg_val.h""" & LF & "#include ""cfg_mac.h""" & LF & "int cfg (void);");     -- Not one which a header
      make ("cfg_val.h", "#define HAVE_X 1");                                                                    -- but defines, as Python's
      make ("cfg_mac.h", "#ifdef __APPLE__" & LF & "#define HAVE_X" & LF & "#endif");                            -- pyconfig.h does.

      check (Lines (to_Draft ([full ("cfg.h")])),
             "%module cfg_c|%{|#include ""cfg.h""|%}|%import  ""cfg_val.h""     // a constant|%import  ""cfg_mac.h""     // nothing|"
           & "%include ""cfg.h""|");

      make ("own_def.h",    "#ifdef OWN_API"                          & LF     -- Not one which the header which uses it defines
                          & "#error OWN_API was previously defined"   & LF     -- itself, in each part, as protobuf's port_def.inc
                          & "#endif"                                  & LF     -- does PROTOBUF_EXPORT, as it is an '#error' to
                          & "#if defined (_WIN32)"                    & LF     -- swig4ada where it is defined ahead.
                          & "#define OWN_API __declspec(dllexport)"   & LF
                          & "#else"                                   & LF
                          & "#define OWN_API"                         & LF
                          & "#endif"                                  & LF
                          & "OWN_API int own (void);");
      make ("own_use.h",    "#include ""own_def.h""" & LF & "OWN_API int use (void);");     -- Nor where one ahead of it defines it.
      make ("own_desc.h",   "#include ""own_use.h""" & LF & "#ifdef SWIG" & LF & "#define OWN_API" & LF & "#endif" & LF & "OWN_API int desc (void);");

      check (Lines (to_Draft ([full ("own_desc.h")])),
             "%module own_desc_c|%{|#include ""own_desc.h""|%}|%import  ""own_def.h""     // a function|%import  ""own_use.h""     // a function|"
           & "%include ""own_desc.h""|");

      make ("uni_norm.h",   "#if 1"                                   & LF     -- But one which it defines only where swig4ada
                          & "# include <s4g_uni_dll.h>"               & LF     -- does not see it, as libunistring's uninorm.h
                          & "#else"                                   & LF     -- does LIBUNISTRING_DLL_VARIABLE, which it has of
                          & "# define UNI_VAR"                        & LF     -- <unistring/woe32dll.h>.
                          & "#endif"                                  & LF
                          & "extern UNI_VAR int uni_v;");
      make ("uni_case.h",   "#include ""uni_norm.h""" & LF & "#define UNI_VAR" & LF & "extern UNI_VAR int uni_w;");

      check (Lines (to_Draft ([full ("uni_case.h")])),
             "%module uni_case_c|%{|#include ""uni_case.h""|%}|#define UNI_VAR|%import  ""uni_norm.h""     // a variable|%include ""uni_case.h""|");
   end Macros_Test;



   procedure Names_Test
   is
      procedure check_Name (Header : in String;   Expected : in String)
      is
      begin
         make (Header, "int f (void);");
         check (to_String (to_Draft ([full (Header)]).Name), Expected);
      end check_Name;

   begin
      check_Name ("my-lib.h",     "my_lib");
      check_Name ("foo++.h",      "foopp");
      check_Name ("_foo__bar.h",  "foo_bar");
      check_Name ("3d.h",         "lib_3d");
      check_Name ("café.h",       "caf");
      check_Name ("--.h",         "library");
      check_Name ("foo/all.h",    "all");

      make  ("foo/some.h", "#include ""all.h""");     -- A header but to gather others has the name of its folder.
      make  ("bar.h",      "#include ""foo/some.h""");
      check (to_String (to_Draft ([full ("foo/some.h"), full ("bar.h")]).Name), "bar");
   end Names_Test;



   procedure imported_Module_Test
   --
   -- What the module binds is not bound again, and the options have what it must be read with.
   --
   is
      the_Draft : Item;
   begin
      make ("low/base.h",   "struct S { int a; };");
      make ("low/base.i",   "%module base_c" & LF & "%include ""base.h""");
      make ("top/top.h",    "#include ""../low/base.h""" & LF & "#include ""more.h""" & LF & "std::string f (struct S s);");
      make ("top/more.h",   "struct M { int b; };");

      the_Draft := to_Draft (Headers => [full ("top/top.h")],
                             Modules => [module_From ("low/base.i", "-DX=""a b"" -I../inc")]);

      check (Lines (the_Draft),                 "%module top_c|%{|#include ""top.h""|%}|%import ""base.i""|%include <std_string.i>|"
                                              & "%include ""more.h""|%include ""top.h""|");
      check (plain_Options (the_Draft),     "-c++ -I" & full ("top") & " -I" & full ("low") & " -I" & full ("inc")
                                              & " ""-DX=a b""");
   end imported_Module_Test;



   procedure macros_Ahead_Test
   --
   -- What an '%import' would bind is told as the macros which the draft and its modules define
   -- ahead of it leave it to swig4ada.
   --
   is
   begin
      make ("api/main.h",   "#define API" & LF & "#include ""sub.h""" & LF & "API int f (void);");
      make ("api/sub.h",    "API int g (void);" & LF & "#ifdef API" & LF & "int h (void);" & LF & "#endif");

      check (Lines (to_Draft ([full ("api/main.h")])),     -- Which the draft defines, as main.h comes after sub.h.
             "%module main_c|%{|#include ""main.h""|%}|#define API|%import  ""sub.h""     // 2 functions|%include ""main.h""|");

      make ("mod/low.h",    "#define LOW_ONE 1");
      make ("mod/low.i",    "%module low_c" & LF & "#define LOW_I" & LF & "%import ""base.h""" & LF & "%include ""low.h""");
      make ("mod/base.h",   "#define LOW_BASE");
      make ("mod/top.h",    "#include ""mid.h""" & LF & "int top (void);");
      make ("mod/mid.h",    "int mid (void);"
                          & LF & "#if LOW_ONE"      & LF & "int one (void);"  & LF & "#endif"
                          & LF & "#ifdef LOW_I"     & LF & "int i (void);"    & LF & "#endif"
                          & LF & "#ifdef LOW_BASE"  & LF & "int base (void);" & LF & "#endif"
                          & LF & "#ifdef LOW_OPT"   & LF & "int opt (void);"  & LF & "#endif"
                          & LF & "#ifdef OTHER"     & LF & "int o (void);"    & LF & "#endif");

      check (Lines (to_Draft (Headers => [full ("mod/top.h")],     -- Which a module, its headers, those it imports and its options define.
                              Modules => [module_From ("mod/low.i", "-DLOW_OPT")])),
             "%module top_c|%{|#include ""top.h""|%}|%import ""low.i""|%import  ""mid.h""     // 5 functions|%include ""top.h""|");
   end macros_Ahead_Test;



   procedure chosen_and_imported_Test
   --
   -- A chosen header which a module binds is but for the others to be compiled with.
   --
   is
      the_Draft : Item;
   begin
      make ("foo.h",       "struct S;");
      make ("foo.i",       "%module foo_c" & LF & "%include ""foo.h""");
      make ("foo_more.h",  "struct S *f (void);");

      the_Draft := to_Draft (Headers => [full ("foo.h"), full ("foo_more.h")],
                             Modules => [module_From ("foo.i")]);

      check (Lines (the_Draft),   "%module foo_more_c|%{|#include ""foo.h""|#include ""foo_more.h""|%}|%import ""foo.i""|%include ""foo_more.h""|");

      the_Draft := to_Draft (Headers => [full ("foo.h")],
                             Modules => [module_From ("foo.i")]);
      fail ("nothing was to be bound, but '" & to_String (the_Draft.Text) & "' was given ... failed !");

   exception
      when nothing_to_Bind =>
         null;
   end chosen_and_imported_Test;



   procedure taken_Name_Test
   --
   -- A module can not import another of its own name.
   --
   is
   begin
      make ("low/Foo.h",   "int f (void);");
      make ("low/Foo.i",   "%include ""Foo.h""");
      make ("low/bar.i",   "%module FOO_c" & LF & "%include ""Foo.h""");
      make ("foo.h",       "int g (void);");

      check (to_String (to_Draft ([full ("foo.h")], [module_From ("low/Foo.i")]).Name),   "foo_2");
      check (to_String (to_Draft ([full ("foo.h")], [module_From ("low/bar.i")]).Name),   "foo_2");
   end taken_Name_Test;



   procedure missing_Header_Test
   is
      the_Draft : Item;
   begin
      the_Draft := to_Draft ([full ("missing.h")]);
      fail ("a missing header gave '" & to_String (the_Draft.Text) & "' ... failed !");

   exception
      when ada.IO_Exceptions.Name_Error =>
         null;
   end missing_Header_Test;



   function Image (Files : in swig4ada_GUI.Filenames.Vector) return String
   --
   -- Each from the scratch folder, after a blank.
   --
   is
      Result : unbounded_String;
   begin
      for Each of Files
      loop
         append (Result, " " & (if swig4ada_GUI.Filenames.is_Within (Each, Folder => scratch_Folder) then Each (Each'First + scratch_Folder'Length + 1 .. Each'Last)
                                                                                                    else Each));
      end loop;

      return to_String (Result);
   end Image;



   procedure headers_Named_Test
   --
   -- Those of a folder of the system's which are a library's are found by its name, nearest
   -- the top, as one deeper is another's.
   --
   is
      function named (Name : in String;   Folder : in String) return String
      is (Image (headers_Named (Name, Folders => [full (Folder)])));

   begin
      make ("hn/s4gnm.h",         "");
      make ("hn/deep/s4gnm.h",    "");     -- Another's, as botan's botan/zlib.h.
      make ("hn/s4gnm/x.h",       "");     -- Those of a folder of the name,
      make ("hn/s4gnm/sub/y.h",   "");     -- not of its folders, as X11/extensions.
      make ("hn/s4gnm/notes.txt", "");
      make ("hn/s4gn.h",          "");     -- Only where none is of the name.

      check (named ("libs4gnm-1.0",   "hn"),   " hn/s4gnm.h hn/s4gnm/x.h");     -- Less 'lib' and the version,
      check (named ("S4GNM",          "hn"),   " hn/s4gnm.h hn/s4gnm/x.h");     -- and case.
      check (named ("s4gzzz",         "hn"),   "");

      make ("hb/s4gbglib.h",      "");     -- One whose name begins with it, as jpeglib.h of libjpeg,
      make ("hb/deep/s4gbg.h",    "");     -- ahead of one of its name which is deeper.

      check (named ("s4gbg",          "hb"),   " hb/s4gbglib.h");

      make ("hw/s4gw/w.h",        "");     -- One whose name begins its, as json of jsoncpp,
      make ("hw/s4gwc.h",         "");
      make ("hw/s4g.h",           "");     -- of four letters at least.

      check (named ("s4gwcpp",        "hw"),   " hw/s4gw/w.h hw/s4gwc.h");

      make ("hd/s4g_dash.h",      "");     -- Less a '-' or a '_', as xcb_icccm.h of xcb-icccm.

      check (named ("s4g-dash-2.0",   "hd"),   " hd/s4g_dash.h");

      make ("hx/s4gxc/dom/d.h",   "");     -- Those below a folder of the name which has none of its own,
      make ("hx/s4gxc/util/u.h",  "");     -- as xercesc/*/*.hpp of xerces-c,

      check (named ("s4g-xc",         "hx"),   " hx/s4gxc/dom/d.h hx/s4gxc/util/u.h");

      make ("hv/s4gv.h",          "");     -- but only where none other is of the name,
      make ("hv/s4gv-1/s4gv/o.h", "");     -- as openssl-1.1/openssl/*.h are of another version.

      check (named ("s4gv",           "hv"),   " hv/s4gv.h");
   end headers_Named_Test;



   procedure package_Headers_Test
   --
   -- The headers of a package which none of its others includes, of those which its own
   -- libraries serve.
   --
   is
      Saved : constant Paths := saved_Paths;


      function Headers_of (Package_Name : in String;   Named_In : in String := "") return String
      is (Image (package_Headers (Package_Name, Named_In => (if Named_In = "" then swig4ada_GUI.Filenames.Vectors.empty_Vector
                                                                              else swig4ada_GUI.Filenames.Vector'[full (Named_In)]))));
   begin
      build ("s4gpk1",    "int pk_open (void) { return 1; }" & LF & "int pk_close (void) { return 2; }");
      build ("s4gpkr",    "int pkr_f (void) { return 3; }");
      build ("s4gmac",    "int s4g_mac_f (void) { return 4; }");
      build ("s4gqt",     "int qt_g (void) { return 5; }" & LF & "int qt_w (void) { return 6; }");
      build ("s4gnamed",  "int nm_f (void) { return 7; }" & LF & "int nm_g (void) { return 8; }");
      build ("s4gcls",    "namespace cls { struct Box { int area (); };   int Box::area () { return 9; } }", Extension => "cpp");
      build ("s4gns",     "namespace outer_1 { struct Box { int area (); };   int Box::area () { return 9; } }", Extension => "cpp");
      build ("s4gdtor",   "namespace dt { struct D { ~D (); };   D::~D () {} }", Extension => "cpp");

      make_Package ("s4gpk1",     "Cflags: -I${prefix}/include/pk1" & LF & "Libs: -L${prefix}/lib -ls4gpk1");
      make_Package ("s4gpkr",     "Requires: s4gpk1" & LF & "Cflags: -I${prefix}/include/pk1" & LF & "Libs: -L${prefix}/lib -ls4gpkr");
      make_Package ("s4gpko",     "Cflags: -I${prefix}/include/pk1/other");
      make_Package ("s4gmac",     "Cflags: -I${prefix}/include/mac" & LF & "Libs: -L${prefix}/lib -ls4gmac");
      make_Package ("s4gqt",      "Cflags: -I${prefix}/include/qt -I${prefix}/include/qt/QtW" & LF & "Libs: -L${prefix}/lib -ls4gqt");
      make_Package ("s4gnamed",   "Libs: -L${prefix}/lib -ls4gnamed");
      make_Package ("s4gpkall",   "Requires: s4gpk1" & LF & "Cflags: -I${prefix}/include/pk1");     -- Of no library of its own.
      make_Package ("s4gcls",     "Cflags: -I${prefix}/include/cls" & LF & "Libs: -L${prefix}/lib -ls4gcls");
      make_Package ("s4gns",      "Cflags: -I${prefix}/include/ns" & LF & "Libs: -L${prefix}/lib -ls4gns");
      make_Package ("s4gdtor",    "Cflags: -I${prefix}/include/dtor" & LF & "Libs: -L${prefix}/lib -ls4gdtor");

      make ("lb/include/pk1/pk.h",          "#include ""pk_types.h""" & LF & "#include ""sub/pk_more.h"""
                                          & LF & "#ifdef __GNUC__" & LF & "#include ""pk_gcc.h""" & LF & "#endif"     -- Only for gcc, as curl.h's typecheck-gcc.h.
                                          & LF & "int pk_open (void);");
      make ("lb/include/pk1/pk_types.h",    "struct pk { int a; };");
      make ("lb/include/pk1/sub/pk_more.h", "#include <pk1/pk_extra.h>" & LF & "int pk_close (void);");     -- From a folder above,
      make ("lb/include/pk1/pk_extra.h",    "int pk_open (void);");                                             -- as gio's <gio/giotypes.h>.
      make ("lb/include/pk1/pk_gcc.h",      "int pk_gcc (void);");
      make ("lb/include/pk1/pkx.h",         "int pkx_f (void);");     -- Another library's, which they do not serve,
      make ("lb/include/pk1/pk_none.h",     "int pk_none (void);");
      make ("lb/include/pk1/pk_all.h",      "#include ""pk.h""" & LF & "#include ""pkx.h""" & LF & "#include ""pk_none.h""");     -- and one of more of those.
      make ("lb/include/pk1/pk_one.h",      "#include ""pk.h""");     -- One of one header adds nothing.
      make ("lb/include/pk1/c1.h",          "#include ""c2.h""" & LF & "int pk_close (void);");     -- Of two which include each other,
      make ("lb/include/pk1/c2.h",          "#include ""c1.h""" & LF & "#include ""c4.h""");          -- the first which leads to the most,
      make ("lb/include/pk1/c4.h",          "int pk_open (void);");                                   -- not one which they lead to.
      make ("lb/include/pk1/pk_bits.h",     "int pk_open (void);" & LF & "int pk_b1 (void);" & LF & "int pk_b2 (void);");     -- As xcb_bitops.h, of one of three.
      make ("lb/include/pk1/private/pp.h",  "int pk_open (void);");     -- Not those of a folder 'private',
      make ("lb/include/pk1/other/o.h",     "int pk_open (void);");     -- nor of that of another package.
      make ("lb/include/pk1/pkr.h",         "int pkr_f (void);");

      make ("lb/include/mac/mac.h",         "#define mac_f s4g_mac_f" & LF & "int mac_f (void);");     -- As gmp's mpz_add, renamed by a macro,
      make ("lb/include/mac/macx.h",        "#define macx_error s4g_mac_f"                                -- but not one which names one alone,
                                          & LF & "int macx_a (void);" & LF & "int macx_b (void);" & LF & "int macx_c (void);");     -- as SDL_image.h.

      make ("lb/include/qt/qglobal.h",      "int qt_g (void);");
      make ("lb/include/qt/QtW/w.h",        "#include <qglobal.h>" & LF & "int qt_w (void);");
      make ("lb/include/qt/QtOther/o.h",    "int qt_w (void);");     -- Of a folder which has another of its own, only its own headers.

      make ("sys/s4gnamed.h",               "#include ""s4gnamed_api.h""" & LF & "#include ""s4gnamed_more.h"""
                                          & LF & "#include <s4gsysx.h>" & LF & "#include <s4gsysy.h>"                 -- Not one of the system's,
                                          & LF & "#include ""../s4gupx.h""" & LF & "#include ""../s4gupy.h""");       -- nor one above it.
      make ("sys/s4gsysx.h",                "int sysx (void);");
      make ("sys/s4gsysy.h",                "int sysy (void);");
      make ("s4gupx.h",                     "int upx (void);");
      make ("s4gupy.h",                     "int upy (void);");
      make ("sys/s4gnone.h",                "int none_f (void);");

      make ("lb/include/cls/box.hpp",       "namespace cls { struct Box { int area (); }; }");     -- Of a member of a class.
      make ("lb/include/cls/other.hpp",     "namespace other { struct T { int f (); }; }");
      make ("lb/include/ns/box.hpp",        "#define NS_BEGIN namespace outer_1 {" & LF & "#define NS_END }"     -- Less its outer scopes, as a macro
                                          & LF & "NS_BEGIN" & LF & "struct Box { int area (); };" & LF & "NS_END");    -- opens xerces's namespace.
      make ("lb/include/ns/other.hpp",      "struct T { int f (); };");
      make ("lb/include/dtor/d.hpp",        "namespace dt { struct D { ~D (); }; }");     -- Of a destructor alone, which Exports gives as 'dt::D'.
      make ("lb/include/dtor/other.hpp",    "namespace dt { struct T { int f (); }; }");
      make ("sys/s4gnamed_api.h",           "int nm_f (void);");     -- Found as it includes them,
      make ("sys/s4gnamed_more.h",          "int nm_g (void);");     -- so it is judged by them.

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("lb_pc"));
      ada.Environment_Variables.set ("LIBRARY_PATH",    full ("lb/lib"));

      check (Headers_of ("s4gpk1"),                   " lb/include/pk1/c1.h lb/include/pk1/pk.h");
      check (Headers_of ("s4gpkr"),                   " lb/include/pk1/pkr.h");          -- Of its own library, not that of what it requires,
      check (Headers_of ("s4gpkall"),                 " lb/include/pk1/c1.h lb/include/pk1/pk.h");     -- but where it has none.
      check (Headers_of ("s4gpko"),                   " lb/include/pk1/other/o.h");      -- All, of one which has no library.
      check (Headers_of ("s4gmac"),                   " lb/include/mac/mac.h");
      check (Headers_of ("s4gqt"),                    " lb/include/qt/QtW/w.h");
      check (Headers_of ("s4gnamed",   Named_In => "sys"),   " sys/s4gnamed.h");         -- By its name, where it has no folder of its own.
      check (Headers_of ("s4gcls"),                   " lb/include/cls/box.hpp");
      check (Headers_of ("s4gns"),                    " lb/include/ns/box.hpp");
      check (Headers_of ("s4gdtor"),                  " lb/include/dtor/d.hpp");
      check (Headers_of ("s4gnone"),                  "");
      check (Headers_of ("s4gnone",    Named_In => "sys"),   "");     -- Not one of a package which pkg-config does not know.

      restore (Saved);

   exception
      when others =>
         restore (Saved);
         raise;
   end package_Headers_Test;



   procedure package_Draft_Test
   --
   -- A draft of a package is named after it less its version, and linked with its libraries
   -- where the rule of those finds none.
   --
   is
      Saved : constant Paths := saved_Paths;


      procedure check_Nothing (Name : in String;   Message : in String)
      --
      -- That the package has nothing to bind, as the Message tells.
      --
      is
      begin
         declare
            the_Draft : constant Item := package_Draft (Name, Headers => package_Headers (Name));
         begin
            fail ("the package '" & Name & "' has nothing to bind, but '" & to_String (the_Draft.Text) & "' was given ... failed !");
         end;

      exception
         when E : nothing_to_Bind =>
            check (ada.Exceptions.exception_Message (E), Message);
      end check_Nothing;

   begin
      build ("s4gpk1",    "int pk_open (void) { return 1; }");

      make_Package ("s4gpk1",       "Cflags: -I${prefix}/include/pk1" & LF & "Libs: -L${prefix}/lib -ls4gpk1");
      make_Package ("s4gver-2.0",   "Cflags: -I${prefix}/include/ver" & LF & "Libs: -L${prefix}/lib -ls4gnolib");     -- As of a library which is not built.
      make_Package ("s4gempty",     "Cflags: -I${prefix}/include/empty");

      make ("lb/include/pk1/pk.h",          "int pk_open (void);");
      make ("lb/include/ver/ver.h",         "int ver_f (void);");
      make ("lb/include/empty/README.txt",  "No headers.");

      ada.Environment_Variables.set ("PKG_CONFIG_PATH", full ("lb_pc"));
      ada.Environment_Variables.set ("LIBRARY_PATH",    full ("lb/lib"));

      declare
         the_Draft : constant Item := package_Draft ("s4gpk1", Headers => package_Headers ("s4gpk1"));
      begin
         check (to_String (the_Draft.Name),        "s4gpk1");
         check (to_String (the_Draft.Libraries),   "-ls4gpk1");
         assert (Index (the_Draft.Text, "%include ""pk1/pk.h""") /= 0,   "its header should be bound ... failed !");
      end;

      declare
         the_Draft : constant Item := package_Draft ("s4gver-2.0", Headers => package_Headers ("s4gver-2.0"));
      begin
         check (to_String (the_Draft.Name),        "s4gver");
         check (to_String (the_Draft.Libraries),   "-ls4gnolib");
      end;

      check_Nothing ("s4gnone",    "pkg-config knows of no package 's4gnone'.");
      check_Nothing ("s4gempty",   "No headers of the package 's4gempty' were found which its own libraries serve.");

      restore (Saved);

   exception
      when others =>
         restore (Saved);
         raise;
   end package_Draft_Test;



   overriding
   procedure set_Up (T : in out Test)
   --
   -- A script stands in for swig4ada, which knows no '-platform-macros', so that a draft makes
   -- its own definitions of the macros of the platform; the tests never run the real swig4ada.
   --
   is
      pragma Unreferenced (T);
   begin
      prior_Path := to_unbounded_String (ada.Environment_Variables.Value ("PATH"));
      make_scratch_Folder;

      make ("no_platform/swig4ada", "#!/bin/sh" & LF & "echo ""swig4ada: Unrecognized option -platform-macros"" >&2" & LF & "exit 1");
      GNAT.OS_Lib.set_Executable (full ("no_platform/swig4ada"));
      ada.Environment_Variables.set ("PATH", full ("no_platform") & ":" & to_String (prior_Path));
   end set_Up;



   overriding
   procedure tear_Down (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      ada.Environment_Variables.set ("PATH", to_String (prior_Path));
      rid_scratch_Folder;
   end tear_Down;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Draft Tests");

      Framework.add_test_Routine (T, one_Header_Test         'Access, "one Header Test");
      Framework.add_test_Routine (T, Order_Test              'Access, "Order Test");
      Framework.add_test_Routine (T, only_Chosen_Test        'Access, "only Chosen Test");
      Framework.add_test_Routine (T, late_Macros_Test        'Access, "late Macros Test");
      Framework.add_test_Routine (T, computed_Includes_Test  'Access, "computed Includes Test");
      Framework.add_test_Routine (T, hidden_Functions_Test   'Access, "hidden Functions Test");
      Framework.add_test_Routine (T, Enumerations_Test       'Access, "Enumerations Test");
      Framework.add_test_Routine (T, mutual_Includes_Test    'Access, "mutual Includes Test");
      Framework.add_test_Routine (T, undoing_Header_Test     'Access, "undoing Header Test");
      Framework.add_test_Routine (T, odd_Definition_Test     'Access, "odd Definition Test");
      Framework.add_test_Routine (T, class_Macro_Test        'Access, "class Macro Test");
      Framework.add_test_Routine (T, needed_Folders_Test     'Access, "needed Folders Test");
      Framework.add_test_Routine (T, defined_Macro_Test      'Access, "defined Macro Test");
      Framework.add_test_Routine (T, value_Include_Test      'Access, "value Include Test");
      Framework.add_test_Routine (T, seen_Include_Test       'Access, "seen Include Test");
      Framework.add_test_Routine (T, bare_Include_Test       'Access, "bare Include Test");
      Framework.add_test_Routine (T, scoped_Include_Test     'Access, "scoped Include Test");
      Framework.add_test_Routine (T, given_Macros_Test       'Access, "given Macros Test");
      Framework.add_test_Routine (T, in_Declaration_Test     'Access, "in Declaration Test");
      Framework.add_test_Routine (T, language_Include_Test   'Access, "language Include Test");
      Framework.add_test_Routine (T, prior_Include_Test      'Access, "prior Include Test");
      Framework.add_test_Routine (T, Standard_Test           'Access, "Standard Test");
      Framework.add_test_Routine (T, Platform_Test           'Access, "Platform Test");
      Framework.add_test_Routine (T, platform_Option_Test    'Access, "platform Option Test");
      Framework.add_test_Routine (T, compiler_Option_Test    'Access, "compiler Option Test");
      Framework.add_test_Routine (T, Library_Test            'Access, "Library Test");
      Framework.add_test_Routine (T, Limits_Test             'Access, "Limits Test");
      Framework.add_test_Routine (T, Declaring_Test          'Access, "Declaring Test");
      Framework.add_test_Routine (T, Called_Test             'Access, "Called Test");
      Framework.add_test_Routine (T, Attribute_Test          'Access, "Attribute Test");
      Framework.add_test_Routine (T, Foreign_Test            'Access, "Foreign Test");
      Framework.add_test_Routine (T, Borrowed_Test           'Access, "Borrowed Test");
      Framework.add_test_Routine (T, Repeated_Test           'Access, "Repeated Test");
      Framework.add_test_Routine (T, Namespace_Test          'Access, "Namespace Test");
      Framework.add_test_Routine (T, Features_Test           'Access, "Features Test");
      Framework.add_test_Routine (T, Clearing_Test           'Access, "Clearing Test");
      Framework.add_test_Routine (T, Ahead_Test              'Access, "Ahead Test");
      Framework.add_test_Routine (T, Members_Test            'Access, "Members Test");
      Framework.add_test_Routine (T, Calls_Test              'Access, "Calls Test");
      Framework.add_test_Routine (T, missing_Types_Test      'Access, "missing Types Test");
      Framework.add_test_Routine (T, Outside_Test            'Access, "Outside Test");
      Framework.add_test_Routine (T, beside_Root_Test        'Access, "beside Root Test");
      Framework.add_test_Routine (T, Layout_Test             'Access, "Layout Test");
      Framework.add_test_Routine (T, Umbrella_Test           'Access, "Umbrella Test");
      Framework.add_test_Routine (T, own_Errors_Test         'Access, "own Errors Test");
      Framework.add_test_Routine (T, import_Comments_Test    'Access, "import Comments Test");
      Framework.add_test_Routine (T, macros_Ahead_Test       'Access, "macros Ahead Test");
      Framework.add_test_Routine (T, gathered_Headers_Test   'Access, "gathered Headers Test");
      Framework.add_test_Routine (T, Folders_Test            'Access, "Folders Test");
      Framework.add_test_Routine (T, library_Includes_Test   'Access, "library Includes Test");
      Framework.add_test_Routine (T, Libraries_Test          'Access, "Libraries Test");
      Framework.add_test_Routine (T, library_Files_Test      'Access, "library Files Test");
      Framework.add_test_Routine (T, Macros_Test             'Access, "Macros Test");
      Framework.add_test_Routine (T, Names_Test              'Access, "Names Test");
      Framework.add_test_Routine (T, imported_Module_Test    'Access, "imported Module Test");
      Framework.add_test_Routine (T, chosen_and_imported_Test'Access, "chosen and imported Test");
      Framework.add_test_Routine (T, taken_Name_Test         'Access, "taken Name Test");
      Framework.add_test_Routine (T, missing_Header_Test     'Access, "missing Header Test");
      Framework.add_test_Routine (T, headers_Named_Test      'Access, "headers Named Test");
      Framework.add_test_Routine (T, package_Headers_Test    'Access, "package Headers Test");
      Framework.add_test_Routine (T, package_Draft_Test      'Access, "package Draft Test");
   end initialize;


end swig4ada_GUI_Tests.Draft;
