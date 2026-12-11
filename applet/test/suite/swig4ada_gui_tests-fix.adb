with
     swig4ada_GUI.Fix,
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Directories,
     ada.Strings.fixed,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Fix
is
   use
        Ahven,
        swig4ada_GUI.Fix,

        ada.Characters.latin_1,
        ada.Strings.unbounded;


   Head : constant String :=   "%module foo_c"     & LF
                             & LF
                             & "%{"                & LF
                             & "#include ""foo.h""" & LF
                             & "%}"                & LF
                             & LF;

   Plain : constant String := Head & "%include ""foo.h""" & LF;     -- An interface file with nothing added to it.


   function full (Name : in String) return String
   is (scratch_Folder & '/' & Name);


   procedure make (Name : in String;   Text : in String)
   --
   -- Makes a file in the scratch folder.
   --
   is
      use ada.Directories;
   begin
      create_Path (containing_Directory (full (Name)));
      swig4ada_GUI.text_File.save (full (Name), Text);
   end make;



   procedure check (Actual : in String;   Expected : in String)
   is
   begin
      assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
   end check;



   function unknown (the_Type : in String;   Hint : in String := "") return String
   is ("foo.h:1: Warning 861: Unable to bind the type '" & the_Type & "', which is not known." & Hint);


   function unbound (the_Function : in String;   Line  : in Positive := 1;
                                                 Class : in String   := "") return String
   is (  "foo.h:" & ada.Strings.fixed.trim (Line'Image, ada.Strings.Left)
       & ": Warning 861: Unable to bind the function '" & the_Function & "'"
       & (if Class = "" then "" else " of class '" & Class & "'")
       & ", as another declaration is bound by that name.");


   Operator : constant String := "foo.h:1: Warning 503: Can't wrap 'operator ==' unless renamed to a valid identifier.";


   function Fixes (Message : in String;   Options : in String := "";
                                          Besides : in String := "";
                                          Text    : in String := Plain) return Vector
   --
   -- Those for the Message of a run on 'foo.i', which had those Besides.
   --
   is
   begin
      make ("foo.i", Text);

      return Fixes_for (Message, Within => to_Context (full ("foo.i"), Options, Messages => Message & LF & Besides),
                                 Text   => Text);
   end Fixes;



   function Labels (the_Fixes : in Vector) return String
   --
   -- Each has a '|' after it.
   --
   is
      Result : unbounded_String;
   begin
      for Each of the_Fixes
      loop
         append (Result, Each.Label & '|');
      end loop;

      return to_String (Result);
   end Labels;



   function applied (the_Fix : in Item;   Text : in String) return String
   --
   -- The Text with the fix made to it, as the main window makes it.
   --
   is
      Result : unbounded_String := to_unbounded_String (Text);
   begin
      for Each of the_Fix.Pieces
      loop
         declare
            Before : Natural := 0;     -- The end of the line before.
         begin
            for Line in 2 .. Each.Line
            loop
               Before := Index (Result, [1 => LF], From => Before + 1);

               if Before = 0
               then
                  Before := Length (Result);
                  exit;
               end if;
            end loop;

            insert (Result, Before + 1, to_String (Each.Text));
         end;
      end loop;

      return to_String (Result);
   end applied;



   procedure library_Files_Test
   is
      Hint      : constant String := " '%include <sys_types.i>' declares it.";
      place     : constant String := "foo.h:1: Warning 861: Unable to bind the function 'place', as its result type 'off_t' is not known.";
      the_Fixes :          Vector;
   begin
      make ("foo.h", "off_t place (FILE *file);");

      the_Fixes := Fixes (unknown ("off_t", Hint));
      check (Labels (the_Fixes), "Add %include <sys_types.i>|");
      check (applied (the_Fixes (1), Plain),   Head
                                             & "%include <sys_types.i>" & LF
                                             & LF
                                             & "%include ""foo.h"""     & LF);

      -- It goes ahead of any types, as they may be made of those which it declares.
      --
      declare
         the_Rest : constant String :=   "typedef off_t Place;" & LF
                                       & LF
                                       & "%include ""foo.h"""   & LF;
      begin
         check (applied (Fixes (unknown ("off_t", Hint), Text => Head & the_Rest) (1), Head & the_Rest),
                Head & "%include <sys_types.i>" & LF & LF & the_Rest);
      end;

      check (Labels (Fixes (unknown ("FILE"))),                             "Add %include <file.i>|");
      check (Labels (Fixes (place, Besides => unknown ("off_t", Hint))),     "Add %include <sys_types.i>|Add %ignore place;|");
   end library_Files_Test;



   procedure Types_Test
   is
      the_Fixes : Vector;
   begin
      make ("foo.h",   "#include ""bar.h"""         & LF
                     & "int f (BarPtr bar);"        & LF);
      make ("bar.h",   "typedef Bar *BarPtr;"       & LF
                     & "typedef struct _Bar Bar;"   & LF
                     & "typedef void *Handle;"      & LF);

      the_Fixes := Fixes (  "foo.h:2: Warning 861: Unable to bind the function 'f', as the type 'BarPtr const *' of its parameter "
                          & "'bar' is not known.");

      check (Labels (the_Fixes), "Add typedef Bar *BarPtr;|Add %ignore f;|");
      check (applied (the_Fixes (1), Plain),   Head
                                             & "// Types which the headers use before they declare them, or without doing so." & LF
                                             & "typedef struct _Bar Bar;" & LF     -- As 'BarPtr' needs it.
                                             & "typedef Bar *BarPtr;"     & LF
                                             & LF
                                             & "%include ""foo.h"""       & LF);

      check (Labels (Fixes (unknown ("Handle"))),                             "Add typedef void *Handle;|");
      check (Labels (Fixes ("foo.h:2: Warning 861: Unable to bind the pointer type 'Bar**', as the type it points to is not known.")),
                                                                              "Add typedef struct _Bar Bar;|");
      check (Labels (Fixes (unknown ("Missing"))),                            "");
      check (Labels (Fixes (unknown ("std::vector<(Bar)>"))),                 "");
   end Types_Test;



   procedure all_Types_Test
   is
      the_Others : constant String :=   unknown ("Two")                                              & LF
                                      & unknown ("off_t", " '%include <sys_types.i>' declares it.")  & LF
                                      & unknown ("Missing")                                          & LF;
      Vague      : constant String := "foo.h:1: Warning 861: Unable to bind the function 'f' of class 'C', as one of its types is not known.";
      the_Fixes  :          Vector;
   begin
      make ("foo.h", "struct One;  struct Two;");

      the_Fixes := Fixes (unknown ("One"), Besides => the_Others);
      check (Labels (the_Fixes), "Add struct One;|Declare 3 of the 4 types which are not known|");
      check (applied (the_Fixes (2), Plain),   Head
                                             & "%include <sys_types.i>" & LF
                                             & LF
                                             & "// Types which the headers use before they declare them, or without doing so." & LF
                                             & "struct One;"            & LF
                                             & "struct Two;"            & LF
                                             & LF
                                             & "%include ""foo.h"""     & LF);

      check (Labels (Fixes (unknown ("One"), Besides => unknown ("Two"))),   "Add struct One;|Declare all 2 types which are not known|");
      check (Labels (Fixes (Vague,           Besides => unknown ("Two"))),   "Declare the type which is not known|");
   end all_Types_Test;



   procedure unsafe_Types_Test
   --
   -- Those which SWIG could not read ahead of the headers, or would read wrongly.
   --
   is
   begin
      make ("foo.h",   "#ifdef WIDE"                       & LF
                     & "typedef long Limb;"                & LF
                     & "#else"                             & LF
                     & "typedef int Limb;"                 & LF
                     & "#endif"                            & LF
                     & "#define CALL"                      & LF
                     & "typedef int (CALL *Callback) ();"  & LF
                     & "typedef enum {Red} Colour;"        & LF
                     & "typedef enum Shade Shade;"         & LF
                     & "typedef __builtin_va_list Args;"   & LF
                     & "typedef struct __Good Good;"       & LF
                     & "typedef Missing Alias;"            & LF
                     & "typedef Round Trip;"               & LF
                     & "typedef Trip Round;"               & LF);

      check (Labels (Fixes (unknown ("Limb"))),       "");     -- Which of them it is depends on 'WIDE'.
      check (Labels (Fixes (unknown ("Callback"))),   "");
      check (Labels (Fixes (unknown ("Colour"))),     "");
      check (Labels (Fixes (unknown ("Shade"))),      "");
      check (Labels (Fixes (unknown ("Args"))),       "");
      check (Labels (Fixes (unknown ("Good"))),       "Add typedef struct __Good Good;|");
      check (Labels (Fixes (unknown ("Alias"),   Besides => unknown ("Missing"))),   "");
      check (Labels (Fixes (unknown ("Trip"),    Besides => unknown ("Round"))),     "");
   end unsafe_Types_Test;



   procedure Namespaces_Test
   --
   -- A message names a type as the header does, be that without its namespace.
   --
   is
   begin
      make ("foo.h", "namespace a { class Foo; namespace b { class Bar; } }" & LF);

      check (Labels (Fixes (unknown ("Foo"),         Options => "-c++")),   "Add namespace a { class Foo; }|");
      check (Labels (Fixes (unknown ("a::Foo"),      Options => "-c++")),   "Add namespace a { class Foo; }|");
      check (Labels (Fixes (unknown ("b::Bar"),      Options => "-c++")),   "Add namespace a { namespace b { class Bar; } }|");
      check (Labels (Fixes (unknown ("c::Bar"),      Options => "-c++")),   "");
   end Namespaces_Test;



   procedure Modules_Test
   --
   -- A type which an imported module has must not be declared again, as that would hide it.
   --
   is
      Text : constant String := "%module foo_c" & LF & "%import ""base.i""" & LF & "%include ""foo.h""" & LF;
   begin
      make ("foo.h",    "#include ""base.h""" & LF & "typedef Base *BasePtr;" & LF);
      make ("base.h",   "struct Base {int i;};" & LF);
      make ("base.i",   "%module base_c" & LF & "%include ""base.h""" & LF);

      check (Labels (Fixes (unknown ("Base"), Text => Text)), "");
      check (applied (Fixes (unknown ("BasePtr"), Text => Text) (1), Text),
               "%module foo_c"           & LF
             & "%import ""base.i"""      & LF
             & LF
             & "// Types which the headers use before they declare them, or without doing so." & LF
             & "typedef Base *BasePtr;"  & LF
             & LF
             & "%include ""foo.h"""      & LF);
   end Modules_Test;



   procedure Ignores_Test
   is
   begin
      make  ("foo.h", "int f (int i);");
      check (Labels (Fixes (unbound ("f"))), "Add %ignore f;|");

      make ("foo.h",   "int f (int i);"                     & LF
                     & "#define OUT"                        & LF
                     & "class Foo {"                        & LF
                     & "public:"                            & LF
                     & "   virtual int f (int i);"          & LF
                     & "};"                                 & LF
                     & "int f (OUT int *i);"                & LF);

      check (Labels (Fixes (unbound ("f"),                 Options => "-c++")),     "Add %ignore ::f (int i);|");
      check (Labels (Fixes (unbound ("f", Line => 7),      Options => "-c++")),     "Add %ignore ::f;|");     -- SWIG has not read the macro.
      check (Labels (Fixes (unbound ("g"),                 Options => "-c++")),     "");
      check (Labels (Fixes (Operator,                      Options => "-c++")),     "Add %ignore operator ==;|");

      -- Were a function of a class ignored, and it virtual, the class might be taken to be abstract.
      --
      check (Labels (Fixes (unbound ("f", 5, "Foo"),       Options => "-c++")),     "Add %warnfilter (861) Foo::f (int i);|");
   end Ignores_Test;



   procedure others_Test
   --
   -- Messages of which nothing is to be done, or nothing more.
   --
   is
   begin
      make ("foo.h", "struct Foo;" & LF & "int f (void);" & LF);

      check (Labels (Fixes ("")),                                                       "");
      check (Labels (Fixes ("Ada binding generated.")),                                 "");
      check (Labels (Fixes ("foo.h:1: Warning 314: type is a ada keyword")),            "");
      check (Labels (Fixes ("foo.i:EOF: Error: Unable to bind the function 'f'.")),     "");
      check (Labels (Fixes ("gone.h:1: Warning 861: Unable to bind the function 'f'.")), "");

      check (Labels (Fixes (unknown ("Foo"), Text => Head & "struct Foo;"    & LF & "%include ""foo.h""")),   "");
      check (Labels (Fixes (unknown ("FILE"), Text => Head & "%include <file.i>" & LF & "%include ""foo.h""")), "");
      check (Labels (Fixes (unbound ("f"),   Text => Head & "%ignore f;"     & LF & "%include ""foo.h""")),   "");
      check (Labels (Fixes (unbound ("f"),   Text => Head & "// %ignore f;"  & LF & "%include ""foo.h""")),   "Add %ignore f;|");
   end others_Test;



   procedure check_Place (Before : in String;   After : in String;   Added : in String := "%ignore operator ==;" & LF)
   --
   -- That what is Added to deal with an operator goes between the two.
   --
   is
   begin
      check (applied (Fixes (Operator, Text => Before & After) (1), Before & After),
             Before & Added & After);
   end check_Place;



   procedure Places_Test
   is
      Own : constant String := "%ignore operator ==;" & LF & LF;     -- A paragraph of its own.
   begin
      make ("foo.h",  "");
      make ("part.i", "%include ""foo.h""" & LF);

      check_Place (Head & "%include <std_string.i>" & LF & LF,          "%include ""foo.h""" & LF,                              Own);
      check_Place (Head,                                                "%include ""part.i""" & LF,                             Own);
      check_Place (Head,                                                "// Of" & LF & "// foo." & LF & "%include ""foo.h""",   Own);
      check_Place (Head,                                                "/* Of" & LF & LF & LF & "foo. */" & LF & "%import ""foo.h""", Own);
      check_Place (Head & "// Of this." & LF & LF,                      "#define API" & LF & "%include ""foo.h""",              Own);
      check_Place (Head,                                                "#ifdef A" & LF & "%include ""foo.h""" & LF & "#endif", Own);
      check_Place ("#ifndef A" & LF & "%module a" & LF & LF,            "%include ""foo.h""" & LF & "#endif",                   Own);
      check_Place (Head & "%ignore f;" & LF,                            LF & "%include ""foo.h""" & LF);
      check_Place (Head & "%ignore f;" & LF & "%warnfilter (1) g;" & LF, "%rename (a) b;" & LF & "%include ""foo.h""" & LF);
   end Places_Test;



   procedure own_Declarations_Test
   --
   -- The interface file includes no header, but has the declarations in itself.
   --
   is
      Own : constant String := "%ignore operator ==;" & LF & LF;
   begin
      check_Place (Head,                        "int f (int i);" & LF & "%ignore g;" & LF & "int g ();" & LF,   Own);
      check_Place (Head,                        "%inline %{" & LF & "int f (int i);" & LF & "%}" & LF,          Own);
      check_Place (Head & "%ignore f;" & LF,    LF & "int f (int i);" & LF);

      -- Neither the body of a directive nor that of a macro is a place to add to.
      --
      check_Place (Head & "%typemap (in) int" & LF & "{" & LF & "   $1 = 0;" & LF & "}" & LF & LF,   "int f (int i);" & LF,   Own);
      check_Place (Head & "%define twice(a)"  & LF & "a" & LF & "a" & LF & "%enddef"    & LF & LF,   "int f (int i);" & LF,   Own);

      check_Place ("",                          "",                                                             "%ignore operator ==;" & LF);
      check_Place ("%module foo_c",             "",                                                             LF & LF & "%ignore operator ==;" & LF);
   end own_Declarations_Test;



   overriding
   procedure set_Up (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      make_scratch_Folder;
   end set_Up;



   overriding
   procedure tear_Down (T : in out Test)
   is
      pragma Unreferenced (T);
   begin
      rid_scratch_Folder;
   end tear_Down;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Fix Tests");

      Framework.add_test_Routine (T, library_Files_Test   'Access, "library Files Test");
      Framework.add_test_Routine (T, Types_Test           'Access, "Types Test");
      Framework.add_test_Routine (T, all_Types_Test       'Access, "all Types Test");
      Framework.add_test_Routine (T, unsafe_Types_Test    'Access, "unsafe Types Test");
      Framework.add_test_Routine (T, Namespaces_Test      'Access, "Namespaces Test");
      Framework.add_test_Routine (T, Modules_Test         'Access, "Modules Test");
      Framework.add_test_Routine (T, Ignores_Test         'Access, "Ignores Test");
      Framework.add_test_Routine (T, others_Test          'Access, "others Test");
      Framework.add_test_Routine (T, Places_Test          'Access, "Places Test");
      Framework.add_test_Routine (T, own_Declarations_Test'Access, "own Declarations Test");
   end initialize;


end swig4ada_GUI_Tests.Fix;
