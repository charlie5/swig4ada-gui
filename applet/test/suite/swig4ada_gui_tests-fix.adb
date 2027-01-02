with
     swig4ada_GUI.Compiler,
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Fix,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Characters.latin_1,
     ada.Directories,
     ada.Environment_Variables,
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


   prior_Path : unbounded_String;     -- The PATH ahead of the stand-in for swig4ada which set_Up puts first.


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

   procedure build (Library : in String;   Text : in String;   is_CPP : in Boolean := False)
   --
   -- Makes the Library of C, of the Text, in the scratch folder, by gcc, or of C++ where is_CPP:
   -- a shared one, else a static one by ar too, where its name ends in '.a'.
   --
   is
      use GNAT.OS_Lib;

      Source  : constant String  := full (Library) & (if is_CPP then ".cpp" else ".c");
      Object  : constant String  := full (Library) & ".o";
      Static  : constant Boolean := ada.Strings.fixed.Tail (Library, 2) = ".a";
      Success : Boolean          := False;


      procedure run (Name : in String;   Arguments : in out Argument_List)
      is
         Program : GNAT.OS_Lib.String_Access := Locate_Exec_On_Path (Name);
      begin
         Success := False;

         if Program /= null
         then
            Spawn (Program.all, Arguments, Success);
         end if;

         free (Program);

         for Each of Arguments
         loop
            free (Each);
         end loop;
      end run;

   begin
      make (Library & (if is_CPP then ".cpp" else ".c"), Text);

      if Static
      then
         declare
            Arguments : Argument_List := [new String'("-c"), new String'("-fPIC"), new String'("-o"), new String'(Object), new String'(Source)];
         begin
            run ("gcc", Arguments);
         end;

         if Success
         then
            declare
               Arguments : Argument_List := [new String'("rcs"), new String'(full (Library)), new String'(Object)];
            begin
               run ("ar", Arguments);
            end;
         end if;
      else
         declare
            Arguments : Argument_List := [new String'("-shared"), new String'("-fPIC"), new String'("-o"), new String'(full (Library)),
                                          new String'(Source)];
         begin
            run ((if is_CPP then "g++" else "gcc"), Arguments);
         end;
      end if;

      assert (Success,   "gcc should make " & Library & " ... failed !");
   end build;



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

      -- Any file which the warning names, as that of socklen_t, since swig4ada d9a1af85.
      --
      check (Labels (Fixes (unknown ("socklen_t", " '%include <sys_socket.i>' declares it."))),   "Add %include <sys_socket.i>|");
   end library_Files_Test;



   procedure Types_Test
   is
      the_Fixes : Vector;
   begin
      make ("foo.h",   "#include ""bar.h"""             & LF
                     & "int f (BarPtr bar);"            & LF);
      make ("bar.h",   "typedef Bar *BarPtr;"           & LF
                     & "typedef struct _Bar Bar;"       & LF
                     & "typedef void *Handle;"          & LF
                     & "typedef unsigned char count_t;" & LF);

      the_Fixes := Fixes (  "foo.h:2: Warning 861: Unable to bind the function 'f', as the type 'BarPtr const *' of its parameter "
                          & "'bar' is not known.");

      check (Labels (the_Fixes), "Add typedef Bar *BarPtr;|Add %ignore f;|");
      check (applied (the_Fixes (1), Plain),   Head
                                             & "// Types which the headers use before they declare them, or without doing so." & LF
                                             & LF
                                             & "typedef struct _Bar Bar;" & LF     -- As 'BarPtr' needs it.
                                             & "typedef Bar *BarPtr;"     & LF
                                             & LF
                                             & "%include ""foo.h"""       & LF);

      check (Labels (Fixes (unknown ("Handle"))),                             "Add typedef void *Handle;|");
      check (Labels (Fixes ("foo.h:2: Warning 861: Unable to bind the pointer type 'Bar**', as the type it points to is not known.")),
                                                                              "Add typedef struct _Bar Bar;|");
      check (Labels (Fixes (unknown ("Missing"))),                            "");
      check (Labels (Fixes (unknown ("std::vector<(Bar)>"))),                 "");

      -- The underlying type of an enumeration.
      --
      check (Labels (Fixes (  "foo.h:2: Warning 862: The size of the enumeration 'Small' is not known, as its underlying type "
                            & "('count_t') is not: it is taken to be of the size of an 'int'.")),
             "Add typedef unsigned char count_t;|");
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

      -- A value which is not known is not of a type.
      --
      declare
         Value : constant String :=   "foo.h:1: Warning 863: Unable to evaluate the value 'n' of the enumeration literal 'm'. Its enumeration "
                                    & "is bound as an integer type, and each literal as a constant of it, which has its value from the "
                                    & "wrapper where it is not known.";
      begin
         check (Labels (Fixes (Value, Besides => the_Others)),                                                      "");
         check (Labels (Fixes (Value, Besides => the_Others & unknown ("std::vector<(int)>"), Options => "-c++")),  "");
      end;

      the_Fixes := Fixes (unknown ("One"), Besides => the_Others);
      check (Labels (the_Fixes), "Add struct One;|Declare 3 of the 4 types which are not known|");
      check (applied (the_Fixes (2), Plain),   Head
                                             & "%include <sys_types.i>" & LF
                                             & LF
                                             & "// Types which the headers use before they declare them, or without doing so." & LF
                                             & LF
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

      -- One type which goes by two names is declared once.
      --
      check (Labels (Fixes (unknown ("Foo"),    Options => "-c++", Besides => unknown ("a::Foo"))),   "Add namespace a { class Foo; }|");
      check (Labels (Fixes (unknown ("a::Foo"), Options => "-c++", Besides => unknown ("Foo"))),      "Add namespace a { class Foo; }|");
   end Namespaces_Test;



   procedure Instances_Test
   --
   -- The instances of templates which the messages are about.
   --
   is
      Vector    : constant String := "std::vector<(foo::Bar,std::allocator<(foo::Bar)>)>";
      Text      : constant String := Head & "%include <std_string.i>" & LF & LF & "%include ""foo.h""" & LF & "%include ""bar.h""" & LF;
      the_Fixes :          swig4ada_GUI.Fix.Vector;


      function Labels (Message : in String;   Besides : in String := "";
                                              Text    : in String := Instances_Test.Text) return String
      is (Labels (Fixes (Message, Options => "-c++", Besides => Besides, Text => Text)));

   begin
      make ("foo.h",   "namespace foo {"                                  & LF
                     & "struct Bar {int i;};"                             & LF
                     & "struct Late;"                                     & LF
                     & "typedef std::map<std::string, Bar> Table;"        & LF
                     & "}"                                                & LF);
      make ("bar.h",   "class User {"                                     & LF
                     & "   std::list<foo::Bar> bars (int i);"             & LF
                     & "   std::set<int>       ages_;"                    & LF
                     & "   foo::Table          table;"                    & LF
                     & "   User (std::vector<int> ages);"                 & LF
                     & "   typedef std::vector<int>::iterator iterator;"  & LF
                     & "   iterator begin ();"                            & LF
                     & "};"                                               & LF
                     & "template <class T> std::set<T> bars (T t);"       & LF);

      the_Fixes := Fixes (unknown (Vector), Options => "-c++", Text => Text);
      check (Labels (the_Fixes), "Add %template (Bar_Vector) std::vector<foo::Bar>;|");
      check (applied (the_Fixes (1), Text),   Head
                                            & "%include <std_string.i>"     & LF
                                            & "%include <std_vector.i>"     & LF
                                            & LF
                                            & "%include ""foo.h"""          & LF
                                            & LF
                                            & "%template (Bar_Vector) std::vector<foo::Bar>;" & LF     -- As 'Bar' is declared there.
                                            & LF
                                            & "%include ""bar.h"""          & LF);

      -- All of them.
      --
      check (Labels (Fixes (unknown (Vector), Options => "-c++", Text => Text, Besides => unknown ("std::vector<(int)>"))),
             "Add %template (Bar_Vector) std::vector<foo::Bar>;|Name all 2 template instances which are not known|");

      check (Labels (Fixes ("foo.h:1: Warning 861: A message of something else, which is not known.", Options => "-c++", Text => Text, Besides => unknown (Vector))),
             "Name the template instance which is not known|");

      -- Not to one of a base class which is known, as no instance mends it: a virtual function which C++ calls by the table
      -- of a base which no type of Ada replaces (swig4ada's warning 864, whose reason may be a class "declared and not
      -- defined", and its 861 of the constructors which that loses), or a base which is ignored, as Ada has but one parent
      -- (its warning 862). SWIG's 401 of a base which is not known is offered it. The 864 and the 861 are offered but the
      -- filter of their class, where swig4ada turns it off so, as the stand-in of set_Up does not (Filters_Test).
      --
      check (Labels (Fixes (  "foo.h:1: Warning 864: Where a type which is derived from class 'Odd' in Ada overrides the virtual function 'many',"
                            & " C++ calls the function of the class still by the table of virtual functions of its base class 'Second', which"
                            & " no type of Ada replaces, as it takes or returns, by value, a class which is declared and not defined.",
                            Options => "-c++", Text => Text, Besides => unknown (Vector))),
             "");
      check (Labels (Fixes (  "foo.h:1: Warning 864: Where a type which is derived from class 'Odd' in Ada overrides the virtual function 'many',"
                            & " C++ may call the function of the class still by the table of virtual functions of its base class 'Second',"
                            & " which no type of Ada replaces, as class 'Second' declares a function of its name which takes as many"
                            & " parameters, and which it may override.",
                            Options => "-c++", Text => Text, Besides => unknown (Vector))),
             "");
      check (Labels (Fixes (  "foo.h:1: Warning 861: Unable to bind the constructors of class 'Odd', as its pure virtual function 'many' is called"
                            & " by the table of virtual functions of its base class 'Second', which no type of Ada replaces: no type which is"
                            & " derived from the class in Ada can define it.",
                            Options => "-c++", Text => Text, Besides => unknown (Vector))),
             "");
      check (Labels (Fixes ("foo.h:1: Warning 862: The base class 'Second' of class 'Odd' is ignored, as multiple inheritance is not supported.",
                            Options => "-c++", Text => Text, Besides => unknown (Vector))),
             "");
      check (Labels (Fixes ("foo.h:1: Warning 401: Nothing known about base class 'Second'. Ignored.", Options => "-c++", Text => Text, Besides => unknown (Vector))),
             "Name the template instance which is not known|");

      -- All of them, with one which can not be made.
      --
      the_Fixes := Fixes (unknown (Vector), Options => "-c++", Text => Text,
                          Besides =>   unknown ("foo::Table")                   & LF
                                     & unknown ("std::vector<(foo::Late)>")     & LF
                                     & unknown ("std::vector<(int)>")           & LF
                                     & unknown ("std::basic_string<(wchar_t)>") & LF);
      check (Labels (the_Fixes), "Add %template (Bar_Vector) std::vector<foo::Bar>;|Name 4 of the 5 template instances which are not known|");
      check (applied (the_Fixes (2), Text),   Head
                                            & "%include <std_string.i>"     & LF
                                            & "%include <std_vector.i>"     & LF
                                            & "%include <std_map.i>"        & LF
                                            & "%include <std_wstring.i>"    & LF
                                            & LF
                                            & "// The instances of templates which the headers use."              & LF
                                            & LF
                                            & "%template (int_Vector) std::vector<int>;"                          & LF
                                            & LF
                                            & "%include ""foo.h"""          & LF
                                            & LF
                                            & "%template (Bar_Vector) std::vector<foo::Bar>;"                     & LF
                                            & "%template (Table) std::map<std::string, foo::Bar>;"                & LF
                                            & LF
                                            & "%include ""bar.h"""          & LF);

      check (Labels (unknown ("std::basic_string<(wchar_t)>")),   "Add %include <std_wstring.i>|");
      check (Labels (unknown ("std::vector<(foo::Late)>")),       "");
      check (Labels (unknown ("std::vector<(foo::Missing)>")),    "");

      -- Where the message does not name the type, it is found by the declaration.
      --
      check (Labels ("bar.h:2: Warning 861: Unable to bind the function 'bars' of class 'User', as one of its types is not known."),
             "Add %template (Bar_List) std::list<foo::Bar>;|Add %warnfilter (861) User::bars (int i);|");
      check (to_String (Fixes (  "bar.h:7: Warning 861: Unable to bind the function 'begin' of class 'User', as its type 'iterator' is declared "
                               & "within an instance of a template and is not shown to the tool, so what it is, is not known.",
                               Options => "-c++", Text => Text) (1).Label),
             "Add %template (int_Vector_Iterator) __gnu_cxx::__normal_iterator<int*, std::vector<int> >;");
      check (to_String (Fixes ("bar.h:9: Warning 861: Unable to bind the function 'bars' of class 'User', as one of its types is not known.",
                               Options => "-c++", Text => Text) (1).Label),
             "Add %template (Bar_List) std::list<foo::Bar>;");     -- Not that of the template, though it is nearer.
      check (Labels ("bar.h:1: Warning 862: The member 'ages' of class 'User' has a type which is not known, so it is left out."),
             "Add %template (int_Set) std::set<int>;|");
      check (Labels ("bar.h:5: Warning 861: Unable to bind the function 'construct' of class 'User', as one of its types is not known."),
             "Add %template (int_Vector) std::vector<int>;|");
      check (Labels (  "bar.h:4: Warning 862: The member 'table' of class 'User' is of a class which is not defined, so its size is not "
                     & "known."),
             "Add %template (Table) std::map<std::string, foo::Bar>;|");

      -- Where a macro begins the namespace, it is found in the messages.
      --
      make ("own.h", "FOO_NAMESPACE_BEGIN" & LF & "template <class T> class Pool {}; struct Own {int i;}; Pool<Own> owns ();" & LF);

      declare
         Vague : constant String := "own.h:2: Warning 861: Unable to bind the function 'owns', as one of its types is not known.";
         Text  : constant String := Head & "%include ""own.h""" & LF;
      begin
         check (to_String (Fixes (Vague, Options => "-c++", Besides => unknown ("Pool<(foo_3::Own)>"), Text => Text) (1).Label),
                "Add %template (Own_Pool) foo_3::Pool<foo_3::Own>;");
         check (Labels (Vague, Text => Text), "Add %ignore ::owns ();|");
      end;

      -- Those which have a name already.
      --
      check (Labels (unknown (Vector), Text => Text & "%template (Any) std::vector<foo::Bar>;"),   "");
      check (Labels (unknown (Vector), Text => Text & "%template(Any) std::vector< foo::Bar > ;"), "");
      check (Labels (unknown (Vector), Text => Text & "%template (bar_vector) std::vector<int>;"),
             "Add %template (Bar_Vector_2) std::vector<foo::Bar>;|");
   end Instances_Test;



   procedure instance_Places_Test
   is
      Message : constant String := unknown ("std::vector<(Foo)>");


      procedure check_Place (Before : in String;   After : in String;   Added : in String)
      is
      begin
         check (applied (Fixes (Message, Options => "-c++", Text => Before & After) (1), Before & After),
                Before & Added & After);
      end check_Place;


      Files : constant String := Head & "%include <std_vector.i>" & LF & LF;
      Line  : constant String := "%template (Foo_Vector) std::vector<Foo>;" & LF;
      Other : constant String := "%template (int_Vector) std::vector<int>;" & LF;

   begin
      make ("foo.h",  "struct Foo {int i;};" & LF);
      make ("bar.h",  "");
      make ("part.i", "%include ""foo.h""" & LF);

      check_Place (Files & "%include ""foo.h""" & LF,                        "",                              LF & Line);
      check_Place (Files & "%include ""foo.h""",                             "",                              LF & LF & Line);
      check_Place (Files & "%include ""foo.h""" & LF,                        "%include ""bar.h""" & LF,       LF & Line & LF);
      check_Place (Files & "%include ""foo.h""" & LF,                        LF & "%include ""bar.h""" & LF,  LF & Line);
      check_Place (Files & "%include ""foo.h""" & LF & LF & Other,           LF & "%include ""bar.h""" & LF,  Line);
      check_Place (Files & "%include ""foo.h""" & LF & Other,                "// Last.",                      Line);
      check_Place (Files & "%import ""foo.h"""  & LF,                        "",                              LF & Line);
      check_Place (Files & "%include ""part.i""" & LF & "%include ""bar.h""" & LF, "",                        LF & Line);     -- It is known only that 'part.i' has it.

      -- Where the interface file has the declarations in itself, it follows them.
      --
      declare
         Own   : constant String := Files & "std::vector<int> ages ();" & LF;
         Table : constant String := "%template (int_Set) std::set<int>;" & LF;


         function applied (Text : in String) return String
         is (applied (Fixes (unknown ("std::vector<(int)>"), Options => "-c++", Text => Text) (1), Text));

      begin
         assert (applied (Own) = Own & LF & "// The instances of templates which the headers use." & LF & LF & Other,
                 "An instance goes after the declarations ... failed !");
         assert (applied (Own & LF & Table & LF & "int f ();" & LF) = Own & LF & Table & Other & LF & "int f ();" & LF,
                 "An instance goes with the others ... failed !");
      end;
   end instance_Places_Test;



   procedure Bases_Test
   --
   -- An instance which a class is derived from must be named ahead of the class.
   --
   is
      function Message (Base : in String;   Line : in Positive := 1;
                                            File : in String   := "foo.h") return String
      is (  File & ":" & ada.Strings.fixed.trim (Line'Image, ada.Strings.Left)
          & ": Warning 401: Nothing known about base class '" & Base & "'. Ignored.");

      Text : constant String := Head & "%include ""base.h""" & LF & "%include ""foo.h""" & LF;

   begin
      make ("base.h",   "template <class T> class Base {T item;};"                       & LF
                      & "struct Early {int i;};"                                         & LF);
      make ("foo.h",    "class Foo  : public Base< int > {};"                            & LF
                      & "class Self : public Base<Self> {};"                             & LF
                      & "template <class T> class Own {};"                               & LF
                      & "class Mine : public Own<int> {};"                               & LF
                      & "template <class T> class Pool : public Base<T> {};"             & LF);

      check (Labels (Fixes (Message ("Base< int >"), "-c++", Text => Text)), "Add %template (int_Base) Base<int>;|");
      check (applied (Fixes (Message ("Base< int >"), "-c++", Text => Text) (1), Text),
               Head
             & "%include ""base.h"""                      & LF
             & LF
             & "%template (int_Base) Base<int>;"          & LF
             & LF
             & "%include ""foo.h"""                       & LF);

      check (Labels (Fixes ("foo.h:1: Warning 862: The base class 'Base<(int)>' of class 'Foo' is not known, and is ignored.", "-c++", Text => Text)),
             "Add %template (int_Base) Base<int>;|");

      -- There is no place between the two, when they are in one header.
      --
      check (Labels (Fixes (Message ("Base< Self >", 2), "-c++", Text => Text)), "");
      check (Labels (Fixes (Message ("Own< int >",   4), "-c++", Text => Text)), "");

      -- A class which is a template is made by the line that names its instance.
      --
      declare
         Pool : constant String := "%template (Early_Pool) Pool<Early>;" & LF;
      begin
         check (applied (Fixes (Message ("Base< Early >", 5), "-c++", Text => Text & LF & Pool) (1), Text & LF & Pool),
                  Head
                & "%include ""base.h"""                   & LF
                & LF
                & "%template (Early_Base) Base<Early>;"   & LF
                & LF
                & "%include ""foo.h"""                    & LF
                & LF
                & Pool);
      end;

      make ("base.h", "");
      make ("foo.h",    "template <class T> class Base {T item;};"                       & LF
                      & "template <class T> class Pool : public Base<T> {};"             & LF);

      declare
         Pool : constant String := "%template (int_Pool) Pool<int>;" & LF;
      begin
         check (applied (Fixes (Message ("Base< int >", 2), "-c++", Text => Text & LF & Pool) (1), Text & LF & Pool),
                Text & LF & "%template (int_Base) Base<int>;" & LF & Pool);
      end;
   end Bases_Test;



   procedure Strings_Test
   --
   -- A string whose allocator SWIG can not work out.
   --
   is
      Message   : constant String :=   "foo.h:1: Warning 861: Unable to bind the function 'f', as its type 'foo::String' is an instance of a "
                                     & "template of which the interface makes none, so its size is not known ('%template' makes one).";
      the_Fixes :          Vector;
   begin
      make ("foo.h",   "namespace foo {"                                                                             & LF
                     & "template <class T> using Choice = std::conditional<SAFE, Safe<T>, std::allocator<T>>::type;" & LF
                     & "using String = std::basic_string<char, std::char_traits<char>, Choice<char>>;"               & LF
                     & "}"                                                                                           & LF);

      the_Fixes := Fixes (Message, "-c++");
      check (Labels (the_Fixes), "Add namespace foo { typedef std::string String; }|");
      check (applied (the_Fixes (1), Plain),
               Head
             & "%include <std_string.i>" & LF
             & LF
             & "// Types which the headers use before they declare them, or without doing so." & LF
             & LF
             & "namespace foo { typedef std::string String; }     // So long as its allocator is that of std::string." & LF
             & LF
             & "%include ""foo.h"""      & LF);

      -- Once it is there, a vector of them is one of 'std::string'.
      --
      declare
         Text : constant String := Head & "namespace foo { typedef std::string String; }" & LF & "%include ""foo.h""" & LF;
      begin
         check (Labels (Fixes (Message, "-c++", Text => Text)), "");
         check (Labels (Fixes (unknown ("std::vector<(foo::String)>"), "-c++", Text => Text)),
                "Add %template (string_Vector) std::vector<std::string>;|");
      end;
   end Strings_Test;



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
             & LF
             & "typedef Base *BasePtr;"  & LF
             & LF
             & "%include ""foo.h"""      & LF);

      -- Nor is an instance of a template to be named again.
      --
      make ("base.i",   "%module base_c" & LF & "%include ""base.h""" & LF & "%template (Bases) std::vector<Base>;" & LF);

      check (Labels (Fixes (unknown ("std::vector<(Base)>"),  Options => "-c++", Text => Text)), "");
      check (Labels (Fixes (unknown ("std::vector<(p.Base)>"), Options => "-c++", Text => Text)),
             "Add %template (Base_Pointer_Vector) std::vector<Base*>;|");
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

      -- A function of a class has its message turned off, and is not ignored.
      --
      check (Labels (Fixes (unbound ("f", 5, "Foo"),       Options => "-c++")),     "Add %warnfilter (861) Foo::f (int i);|");
   end Ignores_Test;



   procedure Linking_Test
   --
   -- Where a library of the folders in which the linker looks, or of those of '-L', defines a
   -- function or variable which the libraries lack, and is named after it, or alone defines it
   -- and half of what they lack, three or more, it is offered to link with it, ahead of leaving
   -- it out, and Fix all links with it alone, as it may define more of what they lack:
   -- TensorFlow's grpc uses upb's _upb_UnreachableFailure, which only libupb.a defines, and
   -- re2's destructor.
   --
   is
      function Missing (Symbol : in String) return String
      is ("foo_wrap.c:(.text+0xc3): undefined reference to `" & Symbol & "'");

      Linked : constant String := "-lxml2 -L" & full ("lk");


      function Labels_of (Messages : in String;   Linked : in String := Linking_Test.Linked) return String
      is
      begin
         make ("foo.i", Plain);
         return Labels (Fixes_for (Messages (Messages'First .. ada.Strings.fixed.Index (Messages & LF, [1 => LF]) - 1),
                                   Within => to_Context (full ("foo.i"), "", Messages => Messages, Linked => Linked),
                                   Text   => Plain));
      end Labels_of;


      function Link (Library : in String;   Symbol : in String) return String
      is ("Link with " & Library & ", which defines " & Symbol & ", which the libraries lack|");

      the_Fix : Item;
   begin
      build ("lk/libgeo.so",       "int geo_open (void) { return 1; }"  & LF & "int geo_Count = 2;" & LF & "int plain (void) { return 3; }");
      build ("lk/libgeo_lib.so",   "int geo_open (void) { return 1; }");     -- As good, but of a longer name.
      build ("lk/libst.a",         "int st_close (void) { return 1; }"  & LF & "int geo_Count = 2;");
      build ("lk/libgiven.so",     "int given_open (void) { return 1; }");
      build ("lk/libnamed.so.1",   "int named_open (void) { return 1; }");     -- Not taken by '-l'.
      build ("lk/libOpenThing.so", "int thA (void) { return 1; }" & LF & "int thB (void) { return 1; }" & LF & "int thC (void) { return 1; }");
      build ("lk/libother.so",     "int thA (void) { return 1; }");
      build ("lk/libshape.so",     "namespace shape"                                                               & LF
                                 & "{"                                                                             & LF
                                 & "   struct Ring { Ring (); ~Ring (); int size () const; bool operator== (const Ring&) const; };" & LF
                                 & "   Ring::Ring () {}"                                                           & LF
                                 & "   Ring::~Ring () {}"                                                          & LF
                                 & "   int  Ring::size () const { return 0; }"                                     & LF
                                 & "   bool Ring::operator== (const Ring&) const { return true; }"                 & LF
                                 & "   template <class T> T  largest (T a, T b) { return a < b ? b : a; }"         & LF
                                 & "   template int largest<int> (int, int);"                                      & LF
                                 & "   double area (int) { return 0.0; }"                                          & LF
                                 & "}",
             is_CPP => True);
      build ("lk/libzq2.so",       "namespace zq2 { struct Box { ~Box (); };  Box::~Box () {} }",
             is_CPP => True);     -- Ahead of the checks, as each library of the folder reads the index again.
      build ("lk/libpqstub2.5.a",  "void *pqStubsPtr = 0;");      -- A stub library of Tcl's,
      build ("lk/libqqstub.a",     "void *qqStubber = 0;");       -- but not one of another symbol.

      check (Labels_of (Missing ("geo_open")),     Link ("-lgeo", "geo_open") & "Add %ignore geo_open;|");     -- Shared,
      check (Labels_of (Missing ("geo_Count")),    Link ("-lgeo", "geo_Count") & "Add %ignore geo_Count;|");   -- ahead of static,
      check (Labels_of (Missing ("_st_close")),    "Add %ignore _st_close;|");
      check (Labels_of (Missing ("st_close")),     Link ("-lst", "st_close") & "Add %ignore st_close;|");      -- else static.
      check (Labels_of (Missing ("plain")),        "Add %ignore plain;|");     -- Not one which is not named after it,
      check (Labels_of (Missing ("given_open"), Linked => Linked & " -lgiven"),
                                                   "Add %ignore given_open;|");     -- nor one which is given, by '-l' or by its file,
      check (Labels_of (Missing ("given_open"), Linked => "-L" & full ("lk") & " " & full ("lk/libgiven.so")),
                                                   "Add %ignore given_open;|");
      check (Labels_of (Missing ("named_open")),   "Add %ignore named_open;|");     -- nor one which '-l' does not take,
      check (Labels_of (Missing ("geo_open"), Linked => "-lxml2"),
                                                   "Add %ignore geo_open;|");     -- nor one of a folder in which the linker does not look,
      check (Labels_of (Missing ("geo::open()")),   "Add %ignore geo::open;|");     -- nor of another scope.
      check (Labels_of (Missing ("pqStubsPtr")),   Link ("-lpqstub2.5", "pqStubsPtr") & "Add %ignore pqStubsPtr;|");     -- Named after it less a 'stub',
      check (Labels_of (Missing ("qqStubber")),    "Add %ignore qqStubber;|");                                             -- where it is its table's pointer.

      -- Of C++, by its plain name, of which the library's outermost scope is named.
      --

      check (Labels_of (Missing ("shape::Ring::~Ring()")),                    Link ("-lshape", "shape::Ring::~Ring()")                    & "Add %ignore shape::Ring::~Ring;|");
      check (Labels_of (Missing ("shape::Ring::Ring()")),                     Link ("-lshape", "shape::Ring::Ring()")                     & "Add %ignore shape::Ring::Ring;|");
      check (Labels_of (Missing ("shape::Ring::size() const")),               Link ("-lshape", "shape::Ring::size() const")               & "Add %ignore shape::Ring::size;|");
      check (Labels_of (Missing ("shape::Ring::operator==(shape::Ring const&) const")),
                                                                                Link ("-lshape", "shape::Ring::operator==(shape::Ring const&) const")
                                                                              & "Add %ignore shape::Ring::operator==;|");
      check (Labels_of (Missing ("int shape::largest<int>(int, int)")),       Link ("-lshape", "int shape::largest<int>(int, int)")       & "Add %ignore shape::largest<int>;|");
      check (Labels_of (Missing ("shape::area(int)")),                        Link ("-lshape", "shape::area(int)")                        & "Add %ignore shape::area;|");
      check (Labels_of (Missing ("shape::volume(int)")),                      "Add %ignore shape::volume;|");     -- Not what it does not define,
      check (Labels_of (Missing ("vtable for shape::Ring")),                  "");     -- nor what no declaration names.
      check (Labels_of (Missing ("zq2::Box::~Box()")),                        Link ("-lzq2", "zq2::Box::~Box()")                          & "Add %ignore zq2::Box::~Box;|");     -- As re2's.

      -- One not named after them, which alone defines three or more of them (libOpenThing).
      --

      check (Labels_of (Missing ("thB") & LF & Missing ("thC") & LF & Missing ("thA")),
               Link ("-lOpenThing", "thB")
             & "Link with -lOpenThing, which defines what the libraries lack|"     -- Not thA, which another defines too.
             & "Add %ignore thB;|"
             & "Leave out all 3 functions and variables which the libraries lack|");
      check (Labels_of (Missing ("thB") & LF & Missing ("thC")),   "Add %ignore thB;|Leave out all 2 functions and variables which the libraries lack|");     -- Not of two,
      check (Labels_of (Missing ("thB") & LF & Missing ("thC") & LF & Missing ("thA") & LF & Missing ("thD") & LF & Missing ("thE") & LF & Missing ("thF") & LF & Missing ("thG")),
             "Add %ignore thB;|Leave out all 7 functions and variables which the libraries lack|");     -- nor of less than half.

      check (Labels_of (Missing ("geo_open") & LF & Missing ("st_close")),
               Link ("-lgeo", "geo_open")
             & "Link with -lgeo and -lst, which define what the libraries lack|"
             & "Add %ignore geo_open;|"
             & "Leave out all 2 functions and variables which the libraries lack|");

      make ("foo.i", Plain);
      the_Fix := sure_Fix (Missing ("geo_open") & LF & Missing ("st_close") & LF & Missing ("plain"),
                           Within => to_Context (full ("foo.i"), "", Messages => Missing ("geo_open") & LF & Missing ("st_close") & LF & Missing ("plain"),
                                                 Linked   => Linked),
                           Text   => Plain);
      check (to_String (the_Fix.Label),        "Link with -lgeo and -lst, which define what the libraries lack");     -- Alone.
      check (the_Fix.Pieces.Length'Image,      " 0");
      check (with_Linked (Linked, the_Fix),    Linked & " -lgeo -lst");
      check (with_Linked ("-lgeo ", the_Fix),  "-lgeo -lst");
      check (with_Linked ("", the_Fix),        "-lgeo -lst");
      check (with_Linked ("-lxml2", (others => <>)),   "-lxml2");
   end Linking_Test;



   procedure Links_Test
   --
   -- A function which the linker tells that the libraries do not have is ignored, by the name
   -- which a declaration of it has.
   --
   is
      function Missing (Symbol : in String) return String
      is ("foo_wrap.cxx:(.text+0x800): undefined reference to `" & Symbol & "'");

      function Labels_of (Symbol : in String;   Text : in String := Plain) return String
      is (Labels (Fixes (Missing (Symbol), Options => "-c++", Text => Text)));

   begin
      make ("foo.h", "int f (int i);" & LF);

      check (Labels (Fixes ("foo_wrap.c:(.text+0xc3): undefined reference to `f'")),   "Add %ignore f;|");
      check (Labels (Fixes ("foo_wrap.c:(.text+0xc3): undefined reference to 'f'")),   "Add %ignore f;|");

      check (Labels (Fixes ("imports.o:(.data.rel+0x8): undefined reference to `lost_count'")),   "Add %ignore lost_count;|");     -- A variable, which a spec imports.

      -- A function of the wrapper, which only a fault of swig4ada leaves out.
      --
      check (Labels_of ("Ada_Shop_less"),                                                       "");
      check (Labels_of ("ada_new_Shop_Shop"),                                                   "");

      -- A function of a class is ignored, not turned off as when it is not bound: else the
      -- binding still does not link.
      --
      check (Labels_of ("shop::Shop::items_under(int) const"),                                  "Add %ignore shop::Shop::items_under;|");
      check (Labels_of ("shop::Shop::add(std::vector<int, std::allocator<int> > const&)"),      "Add %ignore shop::Shop::add;|");
      check (Labels_of ("shop::Shop::stock[abi:cxx11]() const"),                                "Add %ignore shop::Shop::stock;|");
      check (Labels_of ("shop::Shop::Shop()"),                                                  "Add %ignore shop::Shop::Shop;|");
      check (Labels_of ("shop::Shop::~Shop()"),                                                 "Add %ignore shop::Shop::~Shop;|");
      check (Labels_of ("shop::Shop::take() &&"),                                               "Add %ignore shop::Shop::take;|");
      check (Labels_of ("shop::count"),                                                         "Add %ignore shop::count;|");     -- A variable.
      check (Labels_of ("non-virtual thunk to shop::Till::open()"),                             "Add %ignore shop::Till::open;|");

      -- An operator keeps its name whole.
      --
      check (Labels_of ("shop::Money::operator<(shop::Money const&) const"),                    "Add %ignore shop::Money::operator<;|");
      check (Labels_of ("shop::Money::operator()(int)"),                                        "Add %ignore shop::Money::operator();|");
      check (Labels_of ("shop::Money::operator double() const"),                                "Add %ignore shop::Money::operator double;|");

      -- An instance of a template has the type which it returns ahead of its name.
      --
      check (Labels_of ("int shop::largest<int>(int, int)"),                                    "Add %ignore shop::largest<int>;|");
      check (Labels_of ("std::vector<int, std::allocator<int> > shop::all<int>()"),             "Add %ignore shop::all<int>;|");
      check (Labels_of ("shop::List<unsigned int>::sort()"),                                    "Add %ignore shop::List<unsigned int>::sort;|");
      check (Labels_of ("shop::Money& shop::Money::operator<< <int>(int const&)"),              "Add %ignore shop::Money::operator<< <int>;|");     -- So has an operator.
      check (Labels_of ("void shop::Money::put<(shop::Kind)1>(int)"),                           "Add %ignore shop::Money::put<(shop::Kind)1>;|");
      check (Labels_of ("bool shop::less<int, shop::Till::{unnamed type#2}>(int, int)"),        "Add %ignore shop::less;|");     -- Not with a type which has no name,
      check (Labels_of ("bool shop::less<int, shop::._anon_172>(int, int)"),                     "Add %ignore shop::less;|");
      check (Labels_of ("shop::Money& shop::Money::operator<< <shop::._anon_3>(int)"),           "Add %ignore shop::Money::operator<<;|");     -- of an operator too.
      check (Labels_of ("shop::show<int>(int)::{lambda(char*, unsigned long)#1}::operator()(char*, unsigned long) const"),
                                                                                                 "Add %ignore shop::show<int>;|");     -- What is within the body of a function, by the function,
      check (Labels_of ("std::string shop::Till::name() const::{lambda()#2}::operator()() const"),
                                                                                                 "Add %ignore shop::Till::name;|");
      check (Labels_of ("shop::(anonymous namespace)::helper(int)"),                            "");     -- and nothing in a namespace which has no name.

      -- Symbols which the compiler makes for a class, of which no declaration tells.
      --
      check (Labels_of ("vtable for shop::Till"),                                               "");
      check (Labels_of ("typeinfo for shop::Till"),                                             "");
      check (Labels_of ("VTT for shop::Till"),                                                  "");
      check (Labels_of ("guard variable for shop::count"),                                      "");
      check (Labels_of ("unbound"),                                                             "");     -- Nor that by which swig4ada imports a virtual function which it does not bind.

      check (Labels_of ("shop::count", Text => Head & "%ignore shop::count;" & LF & "%include ""foo.h"""),   "");     -- It is there.
      check (Labels (Fixes ("/usr/bin/ld: wrapper.o: in function `Ada_f':")),                               "");
   end Links_Test;



   procedure all_Links_Test
   --
   -- Each which the libraries lack is ignored by one fix too, beside that of the message.
   --
   is
      function Missing (Symbol : in String;   Object : in String := "foo_wrap.o") return String
      is (Object & ":(.text+0x800): undefined reference to `" & Symbol & "'");

      Take       : constant String := Missing ("shop::Shop::take() &&");
      the_Others : constant String :=   Missing ("shop::Shop::add(int)")                  & LF
                                      & Missing ("shop::Shop::add(int, int)")             & LF     -- An overload, which is left out by the same name,
                                      & Missing ("shop::count", Object => "imports.o")    & LF
                                      & Missing ("shop::count")                           & LF     -- and a symbol which another object refers to too.
                                      & Missing ("vtable for shop::Till")                 & LF     -- One of which no declaration tells.
                                      & "/usr/bin/ld: foo_wrap.o: in function `Ada_f':"   & LF;

      function with_Ignores (Lines : in String) return String
      is (Head & Lines & LF & "%include ""foo.h""" & LF);     -- With a blank line after them, as a fix puts them in.

      the_Fixes : Vector;
   begin
      make ("foo.h", "int f (int i);" & LF);

      the_Fixes := Fixes (Take, Options => "-c++", Besides => the_Others);
      check (Labels (the_Fixes),   "Add %ignore shop::Shop::take;|Leave out all 3 functions and variables which the libraries lack|");

      check (Labels (Fixes (Missing ("vtable for shop::Till"), Options => "-c++", Besides => Missing ("shop::count"))),     -- Of a symbol which
             "Leave out the function or variable which the libraries lack|");                                               -- nothing is offered for.
      check (applied (the_Fixes (2), Plain),   with_Ignores (  "%ignore shop::Shop::take;" & LF
                                                             & "%ignore shop::Shop::add;"  & LF
                                                             & "%ignore shop::count;"      & LF));

      -- Those which the interface file has already are not counted, nor added.
      --
      the_Fixes := Fixes (Take, Options => "-c++", Besides => the_Others,
                                Text    => with_Ignores ("%ignore shop::count;" & LF));
      check (Labels (the_Fixes),   "Add %ignore shop::Shop::take;|Leave out 2 of the 3 functions and variables which the libraries lack|");

      the_Fixes := Fixes (Take, Options => "-c++", Besides => the_Others,
                                Text    => with_Ignores ("%ignore shop::Shop::take;" & LF));     -- That of the message.
      check (Labels (the_Fixes),   "Leave out 2 of the 3 functions and variables which the libraries lack|");
      check (applied (the_Fixes (1), with_Ignores ("%ignore shop::Shop::take;" & LF)),
             with_Ignores (  "%ignore shop::Shop::take;" & LF
                           & "%ignore shop::Shop::add;"  & LF
                           & "%ignore shop::count;"      & LF));

      check (Labels (Fixes (Take, Options => "-c++", Besides => the_Others,
                                  Text    => with_Ignores ("%ignore shop::Shop::take;" & LF & "%ignore shop::count;" & LF))),
             "Leave out 1 of the 3 functions and variables which the libraries lack|");     -- That which is left, from another message.

      check (Labels (Fixes (Take, Options => "-c++", Besides => Missing ("shop::Shop::take()"))),
             "Add %ignore shop::Shop::take;|");     -- Of the same name.
   end all_Links_Test;



   procedure Users_Test
   --
   -- An inline function of a header whose code the wrapper has, and which refers to what the
   -- libraries lack, as the linker tells, can not be linked either, so it is ignored too, but
   -- not the wrapper's own function, nor a destructor, nor one of namespace std.
   --
   is
      In_Upb : constant String := "/usr/bin/ld: wrapper.o: in function `upb_Empty':";
      Empty  : constant String := "foo_wrap.cxx:(.text.upb_Empty[upb_Empty]+0x7): undefined reference to `_kUpb_Empty'";
      Again  : constant String := "/usr/bin/ld: foo_wrap.cxx:(.text.upb_Empty[upb_Empty]+0x9): undefined reference to `_kUpb_Empty'";     -- In the same function.
      Own    : constant String := "foo_wrap.cxx:(.text+0x40): undefined reference to `take'";
      Data   : constant String := "/usr/bin/ld: imports.o:(.data.rel+0x8): undefined reference to `lost_count'";
      Raised : constant String := "foo_wrap.cxx:(.text._ZN3ErrC2EPKc[_ZN3ErrC5EPKc]+0x61): undefined reference to `Image<char>::assign(unsigned int)'";
      Till   : constant String := "foo_wrap.cxx:(.text._ZN4TillD2Ev[_ZN4TillD5Ev]+0x13): undefined reference to `vtable for Till'";
      Copy   : constant String := "foo_wrap.cxx:(.text._ZNSt6vectorI4ItemE9push_backERKS0_[_ZNSt6vectorI4ItemE9push_backERKS0_]+0x2a): undefined reference to `Item::Item(Item const&)'";
      Value  : constant String := "foo_wrap.cxx:(.text._ZN16SwigValueWrapperI4ItemEaSERKS0_[_ZN16SwigValueWrapperI4ItemEaSERKS0_]+0x1c): undefined reference to `Item::Item(Item const&)'";
      Held   : constant String := "foo_wrap.cxx:(.text._ZN19SwigAdaValueWrapperI4ItemEaSERKS0_[_ZN19SwigAdaValueWrapperI4ItemEaSERKS0_]+0x2e): undefined reference to `Item::Item(Item const&)'";
      Kept   : constant String := "foo_wrap.cxx:(.text._ZN13SwigAdaHolderI4ItemEaSERKS0_[_ZN13SwigAdaHolderI4ItemEaSERKS0_]+0x2e): undefined reference to `Item::Item(Item const&)'";
      Moved  : constant String := "foo_wrap.cxx:(.text._Z24swig_ada_copied_or_movedI4ItemEvPT_S2_[_Z24swig_ada_copied_or_movedI4ItemEvPT_S2_]+0x13): undefined reference to `Item::Item(Item const&)'";

      Messages : constant String :=   In_Upb                                                                         & LF
                                    & Empty                                                                          & LF
                                    & Again                                                                          & LF
                                    & Data                                                                           & LF     -- Which may follow, in no function.
                                    & "/usr/bin/ld: wrapper.o: in function `Ada_take':"                              & LF     -- The wrapper's own.
                                    & Own                                                                            & LF
                                    & "/usr/bin/ld: wrapper.o: in function `Err::Err(char const*)':"                 & LF     -- A constructor.
                                    & Raised                                                                         & LF
                                    & "/usr/bin/ld: wrapper.o: in function `Till::~Till()':"                         & LF     -- A destructor.
                                    & Till                                                                           & LF
                                    & "/usr/bin/ld: wrapper.o: in function `std::vector<Item>::push_back(Item const&)':" & LF
                                    & Copy                                                                           & LF
                                    & "/usr/bin/ld: wrapper.o: in function `SwigValueWrapper<Item>::operator=(Item const&)':" & LF     -- Of the wrapper's own.
                                    & Value                                                                          & LF
                                    & "/usr/bin/ld: wrapper.o: in function `SwigAdaValueWrapper<Item>::operator=(Item const&)':" & LF     -- Of the wrapper's own too.
                                    & Held                                                                           & LF
                                    & "/usr/bin/ld: wrapper.o: in function `SwigAdaHolder<Item>::operator=(Item const&)':" & LF     -- Any class of the library's,
                                    & Kept                                                                           & LF
                                    & "/usr/bin/ld: wrapper.o: in function `void swig_ada_copied_or_moved<Item>(Item*, Item*)':" & LF     -- and any function.
                                    & Moved                                                                          & LF
                                    & "collect2: error: ld returned 1 exit status"                                   & LF;

      All_of : constant String := "Leave out all 7 functions and variables which the libraries lack, or whose code uses what they lack|";
      Ignore : constant String := "%ignore _kUpb_Empty;" & LF & "%include ""foo.h""" & LF;     -- As a round of 'Fix all' before leaves it.


      function Fixes_of (Message : in String;   Text : in String := Plain) return Vector
      is
      begin
         make ("foo.i", Text);

         return Fixes_for (Message, Within => to_Context (full ("foo.i"), "-c++", Messages => Messages),
                                    Text   => Text);
      end Fixes_of;


      the_Fixes : Vector;

   begin
      make ("foo.h", "int f (int i);" & LF);

      the_Fixes := Fixes_of (Empty);
      check (Labels (the_Fixes),   "Add %ignore _kUpb_Empty;|Add %ignore upb_Empty; (its code uses _kUpb_Empty, which the libraries lack)|" & All_of);
      check (applied (the_Fixes (2), Plain),   Head & "%ignore upb_Empty;" & LF & LF & "%include ""foo.h""" & LF);
      check (applied (the_Fixes (3), Plain),   Head & "%ignore _kUpb_Empty;"           & LF
                                                    & "%ignore upb_Empty;"             & LF
                                                    & "%ignore lost_count;"            & LF
                                                    & "%ignore take;"                  & LF
                                                    & "%ignore Image<char>::assign;"   & LF
                                                    & "%ignore Err::Err;"              & LF
                                                    & "%ignore Item::Item;"            & LF
                                                    & LF & "%include ""foo.h""" & LF);

      check (Labels (Fixes_of (Again)),    "Add %ignore _kUpb_Empty;|Add %ignore upb_Empty; (its code uses _kUpb_Empty, which the libraries lack)|" & All_of);
      check (Labels (Fixes_of (Data)),     "Add %ignore lost_count;|" & All_of);     -- Not in the function before it.
      check (Labels (Fixes_of (Own)),      "Add %ignore take;|"       & All_of);
      check (Labels (Fixes_of (Raised)),   "Add %ignore Image<char>::assign;|Add %ignore Err::Err; (its code uses Image<char>::assign, which the libraries lack)|" & All_of);
      check (Labels (Fixes_of (Till)),     All_of);
      check (Labels (Fixes_of (Copy)),     "Add %ignore Item::Item;|" & All_of);
      check (Labels (Fixes_of (Value)),    "Add %ignore Item::Item;|" & All_of);
      check (Labels (Fixes_of (Held)),     "Add %ignore Item::Item;|" & All_of);
      check (Labels (Fixes_of (Kept)),     "Add %ignore Item::Item;|" & All_of);
      check (Labels (Fixes_of (Moved)),    "Add %ignore Item::Item;|" & All_of);

      -- Where what the libraries lack is ignored already, the function which uses it is still
      -- offered, and Fix all takes it.
      --
      check (Labels (Fixes_of (Empty, Text => Head & Ignore)),
             "Add %ignore upb_Empty; (its code uses _kUpb_Empty, which the libraries lack)|Leave out 6 of the 7 functions and variables which the libraries lack, or whose code uses what they lack|");

      declare
         Two     : constant String := In_Upb & LF & Empty & LF;
         the_Fix : constant Item   := sure_Fix (Two, Within => to_Context (full ("foo.i"), "-c++", Messages => Two),
                                                     Text   => Head & Ignore);
      begin
         check (to_String (the_Fix.Label),   "Add %ignore upb_Empty; (its code uses _kUpb_Empty, which the libraries lack)");
      end;
   end Users_Test;



   procedure Hidden_Test
   --
   -- What the wrapper uses but the compiler does not see declared, as swig4ada sees a part of
   -- a header which the compiler does not, is ignored, as is each such, by one fix too.
   --
   is
      function Implicit (Name : in String;   Line : in Positive := 12) return String
      is (  "foo_wrap.c:" & ada.Strings.fixed.trim (Line'Image, ada.Strings.Left) & ":28: error: implicit declaration of function '"
          & Name & "'; did you mean 'Ada_" & Name & "'? [-Wimplicit-function-declaration]");

      the_Others : constant String :=   Implicit ("g")                                                              & LF
                                      & Implicit ("g", Line => 40)                                                  & LF     -- Again, from another function,
                                      & "foo_wrap.c:5:38: error: 'count' undeclared here (not in a function)"       & LF     -- and a literal, whose value the wrapper reads.
                                      & "foo.h:3:3: error: implicit declaration of function 'h'"                    & LF;    -- Not one of a header.

      function with_Ignores (Lines : in String) return String
      is (Head & Lines & LF & "%include ""foo.h""" & LF);

      function Typed (Line : in Positive;   Column : in Positive;   Name : in String) return String
      is (  "foo_wrap.c:" & ada.Strings.fixed.trim (Line'Image, ada.Strings.Left) & ":" & ada.Strings.fixed.trim (Column'Image, ada.Strings.Left)
          & ": error: '" & Name & "' undeclared (first use in this function)");

      function Scoped (Line : in Positive;   Column : in Positive;   Name : in String) return String
      is (  "foo_wrap.cxx:" & ada.Strings.fixed.trim (Line'Image, ada.Strings.Left) & ":" & ada.Strings.fixed.trim (Column'Image, ada.Strings.Left)
          & ": error: '" & Name & "' was not declared in this scope");

      the_Fixes : Vector;
   begin
      make ("foo.h", "#ifndef __GNUC__" & LF & "void f (int);" & LF & "void g (int);" & LF & "enum { count };" & LF & "#endif" & LF
                   & "int is_shell (void *w);" & LF & "#define is_shell(w) check (w, shell_class)" & LF
                   & "#define SHELL_KIND shell_kind" & LF
                   & "namespace tt { struct convertible { convertible (int); }; }" & LF
                   & "namespace geo { namespace al { struct __attribute__((__aligned__(2))) a2 {}; } }" & LF
                   & "namespace geo { namespace al { namespace in { struct a3 {}; } } }" & LF
                   & "namespace geo { namespace al { struct a4 { struct secret {}; }; } }" & LF
                   & "OPEN_MP struct na_t {}; CLOSE_MP" & LF);

      make ("foo_wrap.c",     "#include ""foo.h"""                               & LF     -- 1
                            & "void Ada_k (void * a_arg1) {"                     & LF
                            & "  keypair *arg1 = 0 ;"                            & LF     -- 3
                            & "  arg1 = (keypair *)a_arg1;"                      & LF
                            & "const int ada_literal_count = (int) (count);"     & LF     -- 5
                            & "  arg2 = keypair (a_arg1);"                       & LF
                            & "const kind ada_literal_red = (kind) (red);"       & LF     -- 7
                            & "const int ada_literal_blue = (int) (blue)  "      & LF
                            & "  result = (int)is_shell(arg1);"                  & LF     -- 9
                            & "  result = (int)not_macro (arg1);"                & LF
                            & "const int ada_literal_SHELL_KIND = (int) (SHELL_KIND);" & LF);     -- 11
      make ("foo_wrap.cxx",   "#include ""foo.h"""                               & LF     -- 1
                            & "void Ada_f (int a_arg1) {"                        & LF
                            & "  int result = (int) shop::Shop::add (a_arg1);"   & LF     -- 3
                            & "  String *arg1 = 0 ;"                             & LF
                            & "  arg1 = new String (a_arg1);"                    & LF     -- 5
                            & "  Text (a_arg1);"                                 & LF
                            & "  Text *arg2 = 0 ;"                               & LF     -- 7
                            & "  scale (a_arg1);"                                & LF
                            & "  arg2 = (Colour) a_arg1;"                        & LF     -- 9
                            & "  double area = area (a_arg1);"                   & LF
                            & "  result = (int) ((arg1)->h);"                    & LF     -- 11
                            & "  jresult = (int) (result);"                      & LF
                            & "  tt::convertible *arg3 = (tt::convertible *) 0 ;" & LF     -- 13
                            & "  arg3 = new tt::convertible (a_arg1);"           & LF
                            & "  geo::al::a2 *arg1 = 0 ;"                        & LF     -- 15
                            & "  arg1 = (geo::al::a2 *)a_arg1;"                  & LF
                            & "  geo::al::in::a3 *arg1 = 0 ;"                    & LF     -- 17
                            & "  geo::al::a4::secret *arg1 = 0 ;"                & LF
                            & "  geo::al::a5::secret *arg1 = 0 ;"                & LF     -- 19
                            & "  f (&geo::al::a4::lock);"                        & LF
                            & "  geo::al::a4::operator== (a, b);"                & LF     -- 21
                            & "  geo::al::operator+ (a, b);"                     & LF
                            & "  mp::na_t *arg1 = 0 ;"                           & LF);   -- 23

      check (Labels (Fixes (Implicit ("f"))),   "Add %ignore f;|");     -- As gcc tells that it is a call, it is not looked for.
      check (Labels (Fixes ("foo_wrap.cxx:3:33: error: 'add' is not a member of 'shop::Shop'", Options => "-c++")),   "Add %ignore shop::Shop::add;|");
      check (Labels (Fixes (Scoped (8, 3, "scale"), Options => "-c++")),   "Add %ignore scale;|");
      check (Labels (Fixes (Scoped (10, 17, "area"), Options => "-c++")),   "Add %ignore area;|");     -- At its place nearest the column.
      check (Labels (Fixes ("foo_wrap.cxx:11:26: error: 'struct geo::C' has no member named 'h'", Options => "-c++")),   "Add %ignore geo::C::h;|");

      -- A type which the headers declare in the scope which g++ tells that it is not a member of,
      -- though the wrapper uses it as a type, as boost hides its is_enum.hpp's int_convertible
      -- from gcc, but not from swig4ada, by BOOST_IS_ENUM, which intrinsics.hpp defines for gcc.
      --
      check (Labels (Fixes ("foo_wrap.cxx:13:7: error: 'convertible' is not a member of 'tt'",
                            Besides => "foo_wrap.cxx:14:14: error: 'convertible' is not a member of 'tt'",
                            Options => "-c++")),                                                         "Add %ignore tt::convertible;|");
      check (Labels (Fixes ("foo_wrap.cxx:13:7: error: 'other' is not a member of 'tt'", Options => "-c++")),   "");     -- Not one which they do not.

      -- So is one within a scope which g++ tells is not declared, at the column of its last part,
      -- as with '-compiler-macros' swig4ada sees boost's 'namespace tt_align_ns' for gcc, of the
      -- type_with_alignment.hpp which boost's optional.hpp includes for C++98, and g++ does not.
      --
      check (Labels (Fixes ("foo_wrap.cxx:15:8: error: 'geo::al' has not been declared",
                            Besides => "foo_wrap.cxx:16:16: error: 'geo::al' has not been declared",
                            Options => "-c++")),                                                         "Add %ignore geo::al::a2;|");
      check (Labels (Fixes ("foo_wrap.cxx:13:3: error: 'tt' has not been declared", Options => "-c++")),     "Add %ignore tt::convertible;|");
      check (Labels (Fixes ("foo_wrap.cxx:14:14: error: 'tt' has not been declared", Options => "-c++")),    "Add %ignore tt::convertible;|");
      check (Labels (Fixes ("foo_wrap.cxx:3:23: error: 'shop' has not been declared", Options => "-c++")),   "");     -- Not one which they do not declare,
      check (Labels (Fixes ("foo_wrap.cxx:15:3: error: 'al' has not been declared", Options => "-c++")),     "");     -- nor where the line has not the scope at the column.
      check (Labels (Fixes ("foo_wrap.cxx:17:8: error: 'geo::al' has not been declared", Options => "-c++")),
             "Add %ignore geo::al::in::a3;|");     -- With the scopes of its own, as boost's 'multiprecision::detail::terminal',
      check (Labels (Fixes ("foo_wrap.cxx:18:8: error: 'geo::al' has not been declared", Options => "-c++")),
             "Add %ignore geo::al::a4::secret;|");     -- and within a class which they declare, as boost hana's 'make_partial_t::secret',
      check (Labels (Fixes ("foo_wrap.cxx:19:8: error: 'geo::al' has not been declared", Options => "-c++")),
             "");                                       -- but not one which they do not.
      check (Labels (Fixes ("foo_wrap.cxx:20:13: error: 'geo::al' has not been declared", Options => "-c++")),
             "Add %ignore geo::al::a4;|");              -- Of a member, its class,
      check (Labels (Fixes ("foo_wrap.cxx:21:8: error: 'geo::al' has not been declared", Options => "-c++")),
             "Add %ignore geo::al::a4;|");              -- as of an operator of it,
      check (Labels (Fixes ("foo_wrap.cxx:22:8: error: 'geo::al' has not been declared", Options => "-c++")),
             "");                                       -- but nothing of an operator of the scope.
      check (Labels (Fixes ("foo_wrap.cxx:23:3: error: 'mp' has not been declared", Options => "-c++")),
             "Add %ignore mp::na_t;|");                 -- So of one which they declare without the scope, as a macro opens it, as MPL's 'mpl_::na'.

      -- Not a type, nor a name which a declaration of the wrapper declares with a type which the
      -- compiler does not know, as it then reads the declaration as an expression.
      --
      check (Labels (Fixes (Typed (7, 31, "kind"))),                                                    "");     -- Nor one within the value of a literal,
      check (Labels (Fixes (Typed (7, 38, "red"))),                                                     "Add %ignore red;|");     -- which is,
      check (Labels (Fixes (Typed (8, 37, "blue"))),                                                    "");     -- where it ends it.
      check (Labels (Fixes (Typed (4, 11, "keypair"))),                                                 "");     -- As that of a cast,
      check (Labels (Fixes (Typed (4, 11, "keypair"),   Besides => Typed (3, 3, "keypair"))),          "");
      check (Labels (Fixes (Typed (6, 10, "keypair"))),                                                 "Add %ignore keypair;|");
      check (Labels (Fixes (Typed (6, 10, "keypair"),
                            Besides => "foo_wrap.c:3:3: error: unknown type name 'keypair'")),           "");     -- or a type, by the 'unknown type name' of gcc
      check (Labels (Fixes (Scoped (6, 3, "Text"),      Besides => Scoped (7, 3, "Text"),
                            Options => "-c++")),                                                         "");     -- or where it is not called.
      check (Labels (Fixes ("foo_wrap.cxx:6:3: error: 'Text' was not declared in this scope",
                            Besides => "foo_wrap.cxx:4:3: error: 'Text' does not name a type",
                            Options => "-c++")),                                                         "");     -- or of g++.
      check (Labels (Fixes (Scoped (4, 3, "String"),    Options => "-c++")),                            "");
      check (Labels (Fixes (Scoped (5, 14, "String"),   Options => "-c++")),                            "");     -- Its construction is no call,
      check (Labels (Fixes (Scoped (4, 12, "arg1"),     Options => "-c++")),                            "");     -- nor its variable a use,
      check (Labels (Fixes (Scoped (9, 11, "Colour"),   Options => "-c++")),                            "");     -- nor a cast,
      check (Labels (Fixes (Scoped (12, 20, "result"),  Options => "-c++")),                            "");     -- nor a value but that of a literal.
      check (Labels (Fixes (Scoped (40, 3, "scale"),    Options => "-c++")),                            "");     -- Nor where the wrapper has no such line,
      check (Labels (Fixes ("bar_wrap.cxx:8:3: error: 'scale' was not declared in this scope", Options => "-c++")),   "");     -- or is not there.
      check (Labels (Fixes (Implicit ("f"), Text => with_Ignores ("%ignore f;" & LF))),   "");     -- It is there.
      check (Labels (Fixes ("foo.h:3:3: error: implicit declaration of function 'h'")),     "");

      -- Where the wrapper's line does not have the name, the function which it calls there by a
      -- macro of a header whose expansion uses it, as X11's XtIsOverrideShell, of Intrinsic.h,
      -- uses the overrideShellWidgetClass of Shell.h, which it does not include.
      --
      check (Labels (Fixes (Typed (9, 17, "shell_class"))),   "Add %ignore is_shell; (its macro uses shell_class)|");
      check (Labels (Fixes (Typed (9, 17, "shell_class"), Besides => Implicit ("f"))),
             "Add %ignore is_shell; (its macro uses shell_class)|Leave out all 2 declarations which the compiler of the wrapper does not see|");
      check (Labels (Fixes (Typed (11, 43, "shell_kind"))),    "Add %ignore SHELL_KIND; (its macro uses shell_kind)|");     -- So of a constant.
      check (Labels (Fixes (Typed (10, 17, "shell_class"))),   "");     -- Not where what is there is no macro of the headers,
      check (Labels (Fixes (Typed (9, 3, "shell_class"))),     "");
      check (Labels (Fixes (Typed (9, 17, "arg1"))),           "");     -- nor where the line has the name.

      -- So where gcc tells of the name at the line of the header whose macro uses it, and then
      -- of the line of the wrapper which expands the macro, as php's main/php.h defines zendlex,
      -- which the wrapper calls, as phplex, which nothing declares.
      --
      check (Labels (Fixes ("foo.h:7:20: error: implicit declaration of function 'shell_lex' [-Wimplicit-function-declaration]",
                            Besides => "foo_wrap.c:9:17: note: in expansion of macro 'is_shell'")),
             "Add %ignore is_shell; (its macro uses shell_lex)|");
      check (Labels (Fixes ("foo.h:7:20: error: implicit declaration of function 'shell_lex' [-Wimplicit-function-declaration]",
                            Besides => "foo.h:9:3: note: in expansion of macro 'is_shell'")),        "");     -- Not where a header expands it,
      check (Labels (Fixes ("foo.h:7:20: error: implicit declaration of function 'shell_lex' [-Wimplicit-function-declaration]",
                            Besides => "foo_wrap.c:9:17: note: in expansion of macro 'shell'")),     "");     -- nor a macro which they do not define.

      the_Fixes := Fixes (Implicit ("f"), Besides => the_Others);
      check (Labels (the_Fixes),   "Add %ignore f;|Leave out all 3 declarations which the compiler of the wrapper does not see|");
      check (applied (the_Fixes (2), Plain),   with_Ignores (  "%ignore f;"     & LF
                                                             & "%ignore g;"     & LF
                                                             & "%ignore count;" & LF));

      check (Labels (Fixes (Implicit ("f"), Besides => the_Others, Text => with_Ignores ("%ignore f;" & LF))),
             "Leave out 2 of the 3 declarations which the compiler of the wrapper does not see|");

      -- Fix all makes the fix of a class within a scope which g++ tells is not declared, as of a
      -- name, as boost's is_enum.hpp includes add_reference.hpp and the like within '#ifndef
      -- BOOST_IS_ENUM', which intrinsics.hpp defines for gcc, which swig4ada sees under
      -- '-compiler-macros' and the draft did not, so that its draft of pending/integer_log2.hpp
      -- bound the 'boost::type_traits::no_type' of yes_no_type.hpp, which g++ does not read, and
      -- Fix all made no round.
      --
      declare
         Scope : constant String := "foo_wrap.cxx:15:8: error: 'geo::al' has not been declared" & LF
                                  & "foo_wrap.cxx:16:16: error: 'geo::al' has not been declared";
      begin
         make ("foo.i", Plain);
         check (to_String (sure_Fix (Scope, Within => to_Context (full ("foo.i"), "-c++", Messages => Scope),
                                            Text   => Plain).Label),
                "Add %ignore geo::al::a2;");
      end;
   end Hidden_Test;



   procedure knowing_Platform
   --
   -- Puts first on the PATH a script which stands in for swig4ada, that knows '-platform-macros'
   -- and defines '__BYTE_ORDER__' with it, as gcc does on most platforms.
   --
   is
   begin
      make ("platform_bin/swig4ada", "#!/bin/sh"                                                  & LF
                                   & "for Each; do Probe=$Each; done"                             & LF
                                   & "sed -e 's/@ __BYTE_ORDER__$/@ __ORDER_LITTLE_ENDIAN__/' \" & LF
                                   & "    -e 's/@ __ORDER_LITTLE_ENDIAN__$/@ 1234/' ""$Probe""");
      GNAT.OS_Lib.set_Executable (full ("platform_bin/swig4ada"));
      ada.Environment_Variables.set ("PATH", full ("platform_bin") & ":" & to_String (prior_Path));
   end knowing_Platform;



   procedure Stopped_Test
   --
   -- An '#error' which a later standard of the language, or a macro of the platform as gcc
   -- defines it, clears.
   --
   is
      function Error (Line : in Positive;   Kind : in String := "Error") return String
      is (  "need.h:" & ada.Strings.fixed.trim (Line'Image, ada.Strings.Left) & ": " & Kind & ": CPP #error ""Wanted"". "
          & "Use the -cpperraswarn option to continue swig processing.");

      Text      : constant String := Head & "%include ""need.h""" & LF;

      Order     : constant String := swig4ada_GUI.Compiler.platform_Macros.Element ("__BYTE_ORDER__");     -- As '__BYTE_ORDER__ __ORDER_LITTLE_ENDIAN__',
      Named     : constant String := Order (Order'First + 15 .. Order'Last);                              -- which names that,

      Comment   : constant String :=   "// swig4ada defines no macro of a compiler, so the headers would stop it at an #error without" & LF
                                     & "// these of the platform, as gcc defines them."                                                & LF;
      Ordered   : constant String := "%define " & Order                                                 & " %enddef" & LF;     -- Not as a constant of the module,
      Defined   : constant String := "%define " & swig4ada_GUI.Compiler.platform_Macros.Element (Named) & " %enddef" & LF;     -- and that is defined too.
      Platform  : constant String := Comment & Ordered & Defined;

      the_Fixes : Vector;
   begin
      make ("need.h",   "#if !defined (__BYTE_ORDER__)"                    & LF     -- 1
                      & "#error ""Unable to determine byte order!"""       & LF     -- 2
                      & "#endif"                                           & LF
                      & "#if __cplusplus < 201703L"                        & LF     -- 4
                      & "#error ""C++17 is needed"""                       & LF     -- 5
                      & "#endif"                                           & LF
                      & "#ifndef __GNUC__"                                 & LF     -- 7
                      & "#error ""not gcc"""                               & LF     -- 8
                      & "#endif"                                           & LF
                      & "int f (int);"                                     & LF);

      the_Fixes := Fixes (Error (2), Text => Text);
      check (Labels (the_Fixes),   "Define __BYTE_ORDER__ ahead of the headers, as gcc does|");
      check (applied (the_Fixes (1), Text),   Head & Platform & LF & "%include ""need.h""" & LF);     -- With what its body names.
      check (Labels (Fixes (Error (2, Kind => "Warning 205"), Text => Text)),   "Define __BYTE_ORDER__ ahead of the headers, as gcc does|");

      the_Fixes := Fixes (Error (5), Options => "-c++", Text => Text);
      check (Labels (the_Fixes),   "Generate with -std=c++17, under which swig4ada does not see this #error|");
      check (to_String (the_Fixes (1).Standard),   "-std=c++17");
      assert (the_Fixes (1).Pieces.is_Empty,   "The standard should be no piece of the text.");

      check (Labels (Fixes (Error (5), Options => "-c++ -std=c++11", Text => Text)),   "Generate with -std=c++17, under which swig4ada does not see this #error|");
      check (Labels (Fixes (Error (5), Options => "-c++ -std=c++20", Text => Text)),   "");     -- Not as swig4ada read it.
      check (Labels (Fixes (Error (5),                                Text => Text)),   "");     -- No standard of C defines '__cplusplus'.
      check (Labels (Fixes (Error (8), Options => "-c++",            Text => Text)),   "");     -- Nor is a macro of the compiler given.

      check (Labels (Fixes (Error (2), Text => Head & "#define __BYTE_ORDER__ 1234" & LF & "%include ""need.h""" & LF)),   "");     -- It is there.
      check (applied (Fixes (Error (2), Text => Head & Defined & "%include ""need.h""" & LF) (1),
                      Head & Defined & "%include ""need.h""" & LF),
             Head & Comment & Ordered & LF & Defined & "%include ""need.h""" & LF);     -- Nor what its body names,

      check (applied (Fixes (Error (2), Text => Head & "#define " & Named & " 1" & LF & "%include ""need.h""" & LF) (1),
                      Head & "#define " & Named & " 1" & LF & "%include ""need.h""" & LF),
             Head & Comment & Ordered & LF & "#define " & Named & " 1" & LF & "%include ""need.h""" & LF);     -- by either directive, of any value,

      check (applied (Fixes (Error (2), Text => Text & "%define " & Named & " 1 %enddef" & LF) (1),
                      Text & "%define " & Named & " 1 %enddef" & LF),
             Head & Comment & Ordered & LF & "%include ""need.h""" & LF & "%define " & Named & " 1 %enddef" & LF);     -- anywhere, as it would be redefined.

      make ("lib.i", "#if !defined (__BYTE_ORDER__)" & LF & "#error ""Wanted""" & LF & "#endif" & LF);
      check (Labels (Fixes ("lib.i:2: Error: CPP #error ""Wanted"".", Text => Text & "%include ""lib.i""" & LF)),   "");           -- Not of an interface file.

      check (applied (Fixes (Error (2), Text => Head & "#define INSIDE" & LF & "%include ""need.h""" & LF) (1),     -- Ahead of what goes with the header.
                      Head & "#define INSIDE" & LF & "%include ""need.h""" & LF),
             Head & Platform & LF & "#define INSIDE" & LF & "%include ""need.h""" & LF);

      knowing_Platform;     -- Where swig4ada knows '-platform-macros', that is offered first.

      the_Fixes := Fixes (Error (2), Text => Text);
      check (Labels (the_Fixes),   "Generate with -platform-macros, which defines gcc's macros of the platform, under which swig4ada does not see this #error|"
                                 & "Define __BYTE_ORDER__ ahead of the headers, as gcc does|");
      assert (the_Fixes (1).Platform and then the_Fixes (1).Pieces.is_Empty,   "the option should be no piece of the text ... failed !");
      assert (not the_Fixes (2).Platform,                                       "the macros should not give the option ... failed !");

      check (Labels (Fixes (Error (2), Options => "-platform-macros", Text => Text)),   "");     -- Not where it is given, as swig4ada then
      check (Labels (Fixes (Error (8), Options => "-c++",             Text => Text)),   "");     -- does not see the '#error', nor where it does not clear one.
      check (Labels (Fixes (Error (2), Options => "-D__BYTE_ORDER__", Text => Text)),   "");     -- Nor where the options define the macro.

      ada.Environment_Variables.set ("PATH", full ("no_platform") & ":" & to_String (prior_Path));     -- Back to the stand-in of set_Up.

      make ("proto.h",   "#ifdef SWIG"                                     & LF     -- As protobuf's arena.h.
                       & "#error ""You cannot SWIG proto headers"""        & LF     -- 2
                       & "#endif"                                          & LF
                       & "int p (void);"                                   & LF);
      declare
         Proto   : constant String := "proto.h:2: Error: CPP #error ""You cannot SWIG proto headers"". Use the -cpperraswarn option to continue swig processing.";
         Text    : constant String := Head & "%include ""proto.h""" & LF;
         Undone  : constant String :=   "// swig4ada defines SWIG, which the compiler of the wrapper does not, and the headers stop" & LF
                                      & "// it at an #error where it is defined, so it is to read them as the compiler does."      & LF
                                      & "#undef SWIG"                                                                              & LF;
         Label   : constant String := "Undefine SWIG ahead of the headers, as the compiler of the wrapper does not define it, after which swig4ada does not see this #error";
      begin
         the_Fixes := Fixes (Proto, Text => Text);
         check (Labels (the_Fixes),                     Label & "|");
         check (applied (the_Fixes (1), Text),          Head & Undone & LF & "%include ""proto.h""" & LF);
         make ("foo.i", Text);
         check (to_String (sure_Fix (Proto, Within => to_Context (full ("foo.i"), "", Messages => Proto),
                                            Text   => Text).Label),
                Label);     -- As it is sure.
         check (Labels (Fixes (Proto, Text => Head & "#undef SWIG" & LF & "%include ""proto.h""" & LF)),   "");     -- Not where it is undefined.
      end;
   end Stopped_Test;



   procedure sure_Fix_Test
   --
   -- The fixes of the messages which can not be wrong, as one: an '%ignore' of what the
   -- libraries lack and of what the compiler does not see, and the first which clears each
   -- '#error'; not that of a type which is not known, which may be wrong.
   --
   is
      function Missing (Symbol : in String) return String
      is ("foo_wrap.o:(.text+0x800): undefined reference to `" & Symbol & "'");

      function Implicit (Name : in String) return String
      is ("foo_wrap.c:12:28: error: implicit declaration of function '" & Name & "' [-Wimplicit-function-declaration]");

      function Error (Line : in Positive;   Kind : in String := "Error") return String
      is (  "need.h:" & ada.Strings.fixed.trim (Line'Image, ada.Strings.Left) & ": " & Kind & ": CPP #error ""Wanted"". "
          & "Use the -cpperraswarn option to continue swig processing.");

      function Sure (Messages : in String;   Options : in String := "";
                                             Text    : in String := Plain) return Item
      is
      begin
         make ("foo.i", Text);
         return sure_Fix (Messages, Within => to_Context (full ("foo.i"), Options, Messages => Messages),
                                    Text   => Text);
      end Sure;

      Text     : constant String := Head & "%include ""need.h""" & LF;
      Order    : constant String := swig4ada_GUI.Compiler.platform_Macros.Element ("__BYTE_ORDER__");
      Named    : constant String := Order (Order'First + 15 .. Order'Last);
      Platform : constant String :=   "// swig4ada defines no macro of a compiler, so the headers would stop it at an #error without" & LF
                                    & "// these of the platform, as gcc defines them."                                                & LF
                                    & "%define " & Order                                                 & " %enddef" & LF
                                    & "%define " & swig4ada_GUI.Compiler.platform_Macros.Element (Named) & " %enddef" & LF;

      Messages : constant String :=   Missing ("a")      & LF
                                    & Implicit ("f")     & LF
                                    & Missing ("b")      & LF     -- Of the fix of all, which each message has, taken once,
                                    & Missing ("a")      & LF
                                    & unknown ("Thing")  & LF     -- not one which may be wrong,
                                    & Error (2)          & LF
                                    & Implicit ("g");             -- and with no line end after the last.

      the_Fix  : Item;
   begin
      make ("foo.h",    "struct Thing;" & LF & "int f (int);" & LF);
      make ("need.h",   "#if !defined (__BYTE_ORDER__)"                              & LF     -- 1
                      & "#error ""Unable to tell"""                                  & LF     -- 2
                      & "#endif"                                                     & LF
                      & "#if __cplusplus < 201703L"                                  & LF     -- 4
                      & "#error ""C++17 is needed"""                                 & LF     -- 5
                      & "#endif"                                                     & LF
                      & "#if __cplusplus < 201103L && !defined (__BYTE_ORDER__)"     & LF     -- 7
                      & "#error ""C++11 or the order is needed"""                    & LF     -- 8
                      & "#endif"                                                     & LF
                      & "int f (int);"                                               & LF);

      check (Labels (Fixes (unknown ("Thing"))),   "Add struct Thing;|");     -- Which may be wrong, so is not sure.

      the_Fix := Sure (Messages, Text => Text);
      check (to_String (the_Fix.Label),   "Leave out all 2 functions and variables which the libraries lack"                  & LF     -- Each on a line,
                                        & "Leave out all 2 declarations which the compiler of the wrapper does not see"     & LF     -- with no line end
                                        & "Define __BYTE_ORDER__ ahead of the headers, as gcc does");                                -- after the last.
      check (applied (the_Fix, Text),   Head & Platform & LF
                                             & "%ignore f;" & LF & "%ignore g;" & LF & LF
                                             & "%ignore a;" & LF & "%ignore b;" & LF & LF
                                             & "%include ""need.h""" & LF);
      check (to_String (the_Fix.Standard),   "");

      the_Fix := Sure (Error (2) & LF & Error (5), Options => "-c++", Text => Text);     -- A standard, where it clears one, and the macros of another.
      check (to_String (the_Fix.Label),   "Define __BYTE_ORDER__ ahead of the headers, as gcc does" & LF & "Generate with -std=c++17, under which swig4ada does not see this #error");
      check (to_String (the_Fix.Standard),   "-std=c++17");
      check (applied (the_Fix, Text),   Head & Platform & LF & "%include ""need.h""" & LF);

      the_Fix := Sure (Missing ("unbound") & LF & Missing ("a"), Text => Text);     -- Each fix once, as that of all, which that of the symbol
      check (to_String (the_Fix.Label),   "Leave out the function or variable which the libraries lack");     -- of swig4ada's is, ignores the other too.
      check (applied (the_Fix, Text),   Head & "%ignore a;" & LF & LF & "%include ""need.h""" & LF);

      the_Fix := Sure (Error (5) & LF & Missing ("a"), Options => "-c++", Text => Text);     -- The standard is kept, though the fix after has none.
      check (to_String (the_Fix.Standard),   "-std=c++17");

      check (Labels (Fixes (Error (8), Options => "-c++", Text => Text)),     -- Of two which clear an '#error',
             "Generate with -std=c++11, under which swig4ada does not see this #error|Define __BYTE_ORDER__ ahead of the headers, as gcc does|");
      the_Fix := Sure (Error (8), Options => "-c++", Text => Text);           -- the standard is taken.
      check (to_String (the_Fix.Standard),   "-std=c++11");
      assert (the_Fix.Pieces.is_Empty,   "The standard alone should be taken ... failed !");

      the_Fix := Sure (Error (2, Kind => "Warning 205"), Text => Text);     -- As under '-cpperraswarn'.
      check (to_String (the_Fix.Label),   "Define __BYTE_ORDER__ ahead of the headers, as gcc does");

      knowing_Platform;     -- Where swig4ada knows '-platform-macros', that is taken, after a standard.

      the_Fix := Sure (Error (2), Text => Text);
      check (to_String (the_Fix.Label),   "Generate with -platform-macros, which defines gcc's macros of the platform, under which swig4ada does not see this #error");
      assert (the_Fix.Platform and then the_Fix.Pieces.is_Empty,   "the option alone should be taken ... failed !");

      the_Fix := Sure (Error (8), Options => "-c++", Text => Text);
      check (to_String (the_Fix.Standard),   "-std=c++11");
      assert (not the_Fix.Platform,   "the standard alone should be taken ... failed !");

      the_Fix := Sure (Error (2) & LF & Missing ("a"), Text => Text);     -- The option is kept, though the fix after has none.
      assert (the_Fix.Platform,   "the option should be kept ... failed !");

      ada.Environment_Variables.set ("PATH", to_String (prior_Path));

      the_Fix := Sure (unknown ("Thing"));     -- Of the text which binds foo.h, as its fix above.
      check (to_String (the_Fix.Label),   "");
      assert (the_Fix.Pieces.is_Empty,   "There should be no fix which is sure ... failed !");

      the_Fix := Sure (Missing ("a"), Text => Head & "%ignore a;" & LF & LF & "%include ""foo.h""" & LF);     -- Nor one which the text has.
      assert (the_Fix.Pieces.is_Empty,   "The fix is there already ... failed !");
   end sure_Fix_Test;



   procedure Folders_Test
   --
   -- A header which the compiler of the wrapper does not find, which another includes, is
   -- found in the folder of the library's tree which has it, the nearest to that one, which
   -- the options are then to give by '-I', as thrust's config.h includes
   -- <cub/detail/detect_cuda_runtime.cuh>, of TensorFlow's third_party/gpus/cuda/cub. It is
   -- sure, as the compiler stops at it.
   --
   is
      function Lost (Includer : in String;   Name : in String) return String
      is (full (Includer) & ":3:10: fatal error: " & Name & ": No such file or directory");

      function Sure (Messages : in String;   Options : in String := "") return Item
      is
      begin
         make ("foo.i", Plain);
         return sure_Fix (Messages, Within => to_Context (full ("foo.i"), Options, Messages => Messages),
                                    Text   => Plain);
      end Sure;

      Found   : constant String := full ("lib/include/third/dep");
      the_Fix : Item;
   begin
      make ("foo.h",                              "int f (int);");
      make ("foo_wrap.c",                         "#include ""foo.h""");
      make ("lib/include/lib/a.h",                "#include <dep/dep.h>");
      make ("lib/include/third/dep/dep/dep.h",    "int dep (void);");
      make ("lib/include/x/tie/tie.h",            "");     -- Two which are as near,
      make ("lib/include/y/tie/tie.h",            "");     -- of which none is taken.

      check (Labels (Fixes (Lost ("lib/include/lib/a.h", "dep/dep.h"))),
             "Generate with -I" & Found & ", the folder of the library's tree which has dep/dep.h|");
      check (to_String (Fixes (Lost ("lib/include/lib/a.h", "dep/dep.h")).first_Element.Folder),   Found);
      check (Labels (Fixes (Lost ("lib/include/lib/a.h", "dep/dep.h"), Options => "-I" & Found)),   "");     -- Not where it is given,
      check (Labels (Fixes (Lost ("lib/include/lib/a.h", "tie/tie.h"))),                             "");     -- nor where two are as near,
      check (Labels (Fixes (Lost ("lib/include/lib/a.h", "none.h"))),                                "");     -- nor where none has it,
      check (Labels (Fixes (Lost ("lib/include/lib/a.h", "/abs/dep.h"))),                            "");     -- nor of an absolute name,
      check (Labels (Fixes (Lost ("foo_wrap.c", "dep/dep.h"))),                                      "");     -- nor where the wrapper includes it.

      the_Fix := Sure (  "foo_wrap.o:(.text+0x800): undefined reference to `f'" & LF     -- Taken among the others.
                       & "In file included from foo_wrap.c:1:"                   & LF
                       & Lost ("lib/include/lib/a.h", "dep/dep.h"));
      check (to_String (the_Fix.Folder),   Found);
      check (to_String (the_Fix.Label),      "Add %ignore f;" & LF
                                           & "Generate with -I" & Found & ", the folder of the library's tree which has dep/dep.h");

      the_Fix := Sure (Lost ("lib/include/lib/a.h", "dep/dep.h"), Options => "-I" & Found);
      check (to_String (the_Fix.Folder),   "");
   end Folders_Test;



   procedure left_Bodies_Test
   --
   -- A body which an earlier run of swig4ada wrote ('-thicken'), beside a spec which a run
   -- without it wrote, which allows none, is to be removed, as GNAT finds a body by its name,
   -- so that the project of the binding fails at it, and so is every other such. Not one which
   -- swig4ada did not write, by its first line, as it is the user's own.
   --
   is
      use type swig4ada_GUI.Filenames.Vector;

      Mark : constant String := "-- This file is generated by SWIG. Please do not modify by hand." & LF & "--" & LF;

      function Left (Name : in String) return String
      is ("out/" & Name & ":4:01: error: spec of this package does not allow a body");     -- Named from the folder of the run.

      Messages  : constant String :=   Left ("foo_c-binding.adb")                                                                     & LF
                                     & "out/foo_c-binding.adb:4:01: error: either remove the body or add pragma Elaborate_Body in the spec" & LF
                                     & Left ("foo_c.adb")                                                                             & LF
                                     & Left ("foo_c-mine.adb");     -- The user's own.

      One       : constant String := "Remove foo_c-binding.adb, a body which an earlier run of swig4ada wrote, as its spec now allows none";
      All_Two   : constant String := "Remove all 2 bodies which an earlier run of swig4ada wrote, as their specs now allow none";

      the_Fixes : Vector;
      the_Fix   : Item;
   begin
      make ("out/foo_c-binding.adb",   Mark & "package body foo_c.Binding is" & LF & "end foo_c.Binding;" & LF);
      make ("out/foo_c.adb",           Mark & "package body foo_c is"         & LF & "end foo_c;"         & LF);
      make ("out/foo_c-mine.adb",             "package body foo_c.Mine is"    & LF & "end foo_c.Mine;"    & LF);

      the_Fixes := Fixes (Left ("foo_c-binding.adb"), Besides => Messages);
      check  (Labels (the_Fixes),   One & "|" & All_Two & "|");
      assert (the_Fixes (1).Removed = [full ("out/foo_c-binding.adb")],                          "the body should be removed ... failed !");
      assert (the_Fixes (2).Removed = [full ("out/foo_c-binding.adb"), full ("out/foo_c.adb")],   "both bodies should be removed ... failed !");
      assert (the_Fixes (1).Pieces.is_Empty,                                                      "the interface file should not change ... failed !");

      check (Labels (Fixes (Left ("foo_c.adb"))),                          "Remove foo_c.adb, a body which an earlier run of swig4ada wrote, as its spec now allows none|");
      check (Labels (Fixes (Left ("foo_c-mine.adb"), Besides => Messages)), "");     -- Not the user's own,
      check (Labels (Fixes (Left ("foo_c-gone.adb"), Besides => Messages)), "");     -- nor one which is not there.

      -- Fix all removes them, as the binding builds only without them.
      --
      make ("foo.i", Plain);
      the_Fix := sure_Fix (Messages, Within => to_Context (full ("foo.i"), "", Messages => Messages),
                                     Text   => Plain);
      check  (to_String (the_Fix.Label),   All_Two);
      assert (the_Fix.Removed = [full ("out/foo_c-binding.adb"), full ("out/foo_c.adb")],   "Fix all should remove both bodies ... failed !");
      assert (the_Fix.Pieces.is_Empty,                                                      "Fix all should not change the interface file ... failed !");

      -- One which has been removed since is not offered.
      --
      ada.Directories.delete_File (full ("out/foo_c.adb"));
      check (Labels (Fixes (Left ("foo_c-binding.adb"), Besides => Messages)),   One & "|");
   end left_Bodies_Test;



   procedure no_Forms_Test
   --
   -- The warnings of '-thicken' of a string which is given no form of Ada, each at the first
   -- line of the interface file, want no fix: the subprogram is bound, but in its form of C.
   --
   is
      Warnings : constant array (Positive range <>) of unbounded_String
        := [to_unbounded_String ("foo.i:1: Warning 861: The function 'construct' of 'foo_c.Twice' is given no form which takes a 'String', "
                               & "as an earlier function of its name has that form."),
            to_unbounded_String ("foo.i:1: Warning 861: The function 'construct' of 'foo_c.Shape' is given no form which takes a 'String', "
                               & "as its class is abstract."),
            to_unbounded_String ("foo.i:1: Warning 861: The function 'coined' of 'foo_c.Binding' is given no form which returns a 'String', "
                               & "as the procedure which frees its result is not bound."),
            to_unbounded_String ("foo.i:1: Warning 861: The constant 'WIDE_SMILE' of 'foo_c' is given no string of Ada, as such a string "
                               & "cannot hold one of its characters.")];
   begin
      make ("foo.h", "struct Twice { Twice (const char *); Twice (const std::string &); };");

      for Each of Warnings
      loop
         check (Labels (Fixes (to_String (Each), Options => "-c++ -thicken")),   "");
      end loop;
   end no_Forms_Test;



   procedure unsized_Enum_Test
   --
   -- swig4ada leaves out a function which takes or returns an enumeration that a header declares
   -- and nothing defines, as it has no size: the type is known, so it is not to be declared, and
   -- what is offered is to leave the function out, as the warning tells.
   --
   is
      function unsized (Name : in String) return String
      is ("foo.h:3: Warning 861: Unable to bind the function '" & Name & "', as its type 'level' is an enumeration which is "
        & "declared and not defined in the interface, so its size is not known.");
   begin
      make ("foo.h",   "struct ctx;"                                  & LF
                     & "enum level;"                                  & LF
                     & "int set_level (struct ctx *c, enum level l);" & LF
                     & "enum level get_level (struct ctx *c);"        & LF);

      check (Labels (Fixes (unsized ("set_level"), Besides => unsized ("get_level"))),   "Add %ignore set_level;|");

      -- An enumeration which only its typedef declares (since swig4ada abb17daa), which the
      -- warning names by the typedef.
      --
      make ("foo.h",   "typedef enum level level_t;"           & LF
                     & "int put (level_t l);"                  & LF
                     & "level_t take (void);"                  & LF);

      check (Labels (Fixes (  "foo.h:2: Warning 861: Unable to bind the function 'put', as its type 'level_t' is an enumeration "
                            & "which is declared and not defined in the interface, so its size is not known.")),
             "Add %ignore put;|");
   end unsized_Enum_Test;



   procedure Features_Test
   --
   -- A function which a header calls, which the C library declares only where a macro of its
   -- features is defined ahead of its first header, as glibc does 'memrchr' on _GNU_SOURCE,
   -- which a header of the library defines too late for the wrapper, as php's php_config.h,
   -- is had by giving the macro in the options, as gcc defines it at the end of the wrapper.
   --
   is
      Implicit : constant String := full ("ft/use.h") & ":4:56: error: implicit declaration of function 'memrchr'; did you mean 'memchr'? [-Wimplicit-function-declaration]";
      Label    : constant String := "Generate with -D_GNU_SOURCE=1, which the headers define for the C library, too late, as the wrapper includes its headers ahead of theirs";

      function Sure (Messages : in String;   Options : in String := "") return Item
      is
      begin
         make ("foo.i", Plain);
         return sure_Fix (Messages, Within => to_Context (full ("foo.i"), Options, Messages => Messages),
                                    Text   => Plain);
      end Sure;

      the_Fix : Item;
   begin
      make ("foo.h",       "int f (int);");
      make ("ft/conf.h",   "#ifndef _GNU_SOURCE" & LF & "# define _GNU_SOURCE 1" & LF & "#endif");
      make ("ft/use.h",    "#include <string.h>"                                                                   & LF
                         & "#include ""conf.h"""                                                                   & LF
                         & "#include ""../foo.h"""                                                                 & LF
                         & "static inline const void *r (const void *s, int c, size_t n) { return memrchr (s, c, n); }");
      make ("foo_wrap.c",  "#include <stdio.h>" & LF & "#include ""ft/use.h""");

      check (Labels (Fixes (Implicit)),   Label & "|");
      check (Fixes (Implicit).first_Element.Defined (1),   "-D_GNU_SOURCE=1");
      check (Labels (Fixes (Implicit, Options => "-D_GNU_SOURCE")),    "");     -- Not where they define it,
      check (Labels (Fixes (Implicit, Options => "-c++")),             "");     -- nor in C++, as g++ defines it,
      assert (ada.Strings.fixed.Index (Labels (Fixes ("foo_wrap.c:2:3: error: implicit declaration of function 'memrchr'")), "-D_GNU_SOURCE") = 0,
              "nor of a call of the wrapper's own, which is that of a declaration that the compiler does not see ... failed !");

      the_Fix := Sure (Implicit);
      check (to_String (the_Fix.Label),   Label);
      assert (Natural (the_Fix.Defined.Length) = 1 and then the_Fix.Defined (1) = "-D_GNU_SOURCE=1",   "the option should be taken ... failed !");
   end Features_Test;


   procedure Handles_Test
   --
   -- A type which swig4ada took for a handle, as the interface file alone declared it, which the
   -- wrapper's check finds is none, or which swig4ada warns of, as Berkeley DB's db.h has 'typedef u_int32_t db_pgno_t;', of
   -- glibc's <sys/types.h>, which swig4ada does not read, is declared ahead of the headers as the
   -- headers which they include declare it, but for what they declare themselves, where that
   -- shows swig4ada all of it.
   --
   is
      function Check (Name : in String) return String     -- As gcc words it in a wrapper of C.
      is (  full ("foo_wrap.c") & ":634:55: error: static assertion failed: ""swig4ada: \'" & Name & "\' is read as an address in "
          & "\'foo_c.page.size\', and is no handle of that size: show the tool the definition of the type.""");

      Heading  : constant String := "// Types which the headers use before they declare them, or without doing so." & LF & LF;
      U32      : constant String := "typedef unsigned int __u32;"   & LF & "typedef __u32 u32;" & LF;
      U16      : constant String := "typedef unsigned short __u16;" & LF & "typedef __u16 u16;" & LF;

      Messages : constant String := Check ("page_t") & LF & Check ("u32") & LF & Check ("u16") & LF & Check ("Hidden");
      All_of   : constant String := "Add the declarations of 3 of the 4 types which swig4ada took for handles, as nothing showed it what they are|";

      function Label (Name : in String;   Last : in String := "typedef __u32 u32;") return String
      is ("Add " & Last & " and the type which it uses, so that swig4ada knows what " & Name & " is, which it took for a handle|");

      the_Fix : Item;
   begin
      make ("lib/types.h",   U32 & U16
                           & "#ifdef BIG"                          & LF     -- One of which the headers have typedefs which differ.
                           & "typedef unsigned long u64;"          & LF
                           & "#else"                               & LF
                           & "typedef unsigned long long u64;"     & LF
                           & "#endif"                              & LF);
      make ("foo.h",   "#include ""lib/types.h"""                                                        & LF
                     & "typedef u32 page_t;"                                                             & LF
                     & "struct Hidden;"                                                                  & LF
                     & "struct page { page_t size; u32 flags; u16 count; u64 total; struct Hidden h; };" & LF);

      check (Labels (Fixes (Check ("page_t"), Besides => Messages)),       Label ("page_t") & All_of);     -- Not its own typedef, which swig4ada reads.
      check (Labels (Fixes (Check ("u32"))),                               Label ("u32"));
      check (Labels (Fixes (Check ("Hidden"), Besides => Messages)),       All_of);     -- Nothing of its own, as a structure which swig4ada knows by name alone,
      check (Labels (Fixes (Check ("Hidden"))),                            "");
      check (Labels (Fixes (Check ("u64"))),                               "");         -- nor of what may be wrong.
      check (Labels (Fixes (Check ("u32"), Besides => Check ("page_t"))),  Label ("u32"));     -- Nor all, where it adds no more.

      the_Fix := Fixes (Check ("page_t")).first_Element;
      check (to_String (the_Fix.Pieces (1).Text),   Heading & U32 & LF);     -- A paragraph of their own.
      check (Labels (Fixes (Check ("u32"), Text => applied (the_Fix, Plain))),   "");     -- Nothing, once the interface file has them.

      check (Labels (Fixes (  "foo_wrap.cxx:666:95: error: static assertion failed: swig4ada: 'u16' is read as an address in "
                            & "'foo_c.page.count', and is no handle of that size: show the tool the definition of the type.",
                            Options => "-c++")),
             Label ("u16", Last => "typedef __u16 u16;"));     -- As g++ words it.

      make ("foo.i", Plain);
      the_Fix := sure_Fix (Messages, Within => to_Context (full ("foo.i"), "", Messages => Messages),
                                     Text   => Plain);
      check (to_String (the_Fix.Label) & '|',       All_of);     -- Fix all makes them all, as one.
      check (to_String (the_Fix.Pieces (1).Text),   Heading & U32 & U16 & LF);

      -- Of swig4ada's warning 865, as it warns of each such type when the binding is generated,
      -- though it may be a handle, so that it is turned off too, but Fix all takes only its
      -- declarations, which are the headers' own, as the type may be no handle.
      --
      declare
         Warning : constant String :=   "foo.h:2: Warning 865: The type 'u32' is defined by nothing which the tool is shown. It is read as an "
                                      & "address in 'foo_c.page.flags' where no function of the wrapper asks the compiler what it is: that is "
                                      & "right for a handle of the size of an address alone, and the wrapper does not compile where the type is "
                                      & "anything else. Show the tool the definition of the type.";
         Filter  : constant String := "Add %warnfilter (865) u32; ahead of the headers, where u32 is a handle of the size of an address, as swig4ada takes it to be|";
      begin
         check (Labels (Fixes (Warning)),                                   Label ("u32") & Filter);
         check (Labels (Fixes (Warning, Besides => Check ("u16"))),         Label ("u32") & Filter
                                                                          & "Add the declarations of all 2 types which swig4ada took for handles, as nothing showed it what they are|");
         check (Labels (Fixes (Warning, Text => Plain & "%warnfilter (865) u32;" & LF)),     Label ("u32"));
         check (to_String (Fixes (Warning).last_Element.Pieces (1).Text),   "%warnfilter (865) u32;" & LF & LF);

         make ("foo.i", Plain);
         the_Fix := sure_Fix (Warning, Within => to_Context (full ("foo.i"), "", Messages => Warning),
                                       Text   => Plain);
         check (to_String (the_Fix.Label) & '|',       Label ("u32"));
         check (to_String (the_Fix.Pieces (1).Text),   Heading & U32 & LF);

         declare
            Tight : constant String :=   "%module foo_c" & LF & "%{" & LF & "#include ""foo.h""" & LF & "%}" & LF     -- No blank line ahead of the headers, so that the filter begins a paragraph.
                                       & "%include ""foo.h""" & LF;
         begin
            make ("foo.i", Tight);
            check (to_String (sure_Fix (Warning, Within => to_Context (full ("foo.i"), "", Messages => Warning),
                                                 Text   => Tight).Label) & '|',
                   Label ("u32"));
            make ("foo.i", Plain);
         end;

         -- Since swig4ada 71bb9c3a, a type which members alone hold, each reached by the address
         -- which a function of the wrapper gives, is told of in other words, and is not checked.
         --
         declare
            function Reached (Name : in String) return String
            is (  "foo.h:4: Warning 865: The type '" & Name & "' is defined by nothing which the tool is shown. It is reached by "
                & "its address in 'foo_c.page.h', and in 1 place more, where a function of the wrapper returns that address, which "
                & "is right whatever the type is: what a program reads or sets there is an address, which is right for a handle of "
                & "the size of an address alone, and nothing checks that the type is one. Show the tool the definition of the type.");
         begin
            check (Labels (Fixes (Reached ("u16"))),      Label ("u16", Last => "typedef __u16 u16;")
                                                        & "Add %warnfilter (865) u16; ahead of the headers, where u16 is a handle of the size of an address, as swig4ada takes it to be|");
            check (Labels (Fixes (Reached ("Hidden"))),   "Add %warnfilter (865) Hidden; ahead of the headers, where Hidden is a handle of the size of an address, as swig4ada takes it to be|");
            check (to_String (sure_Fix (Reached ("Hidden"), Within => to_Context (full ("foo.i"), "", Messages => Reached ("Hidden")),
                                                            Text   => Plain).Label),
                   "");     -- Nothing sure, where the headers can not show it.
         end;
      end;

      -- Of a member of such a type which no declaration can show, as a structure which swig4ada
      -- knows by name alone, the member is left out, by its name in the function of the wrapper
      -- which gives its address, as swig4ada makes it, as its class is laid out by C alone.
      --
      declare
         function Held (Name : in String;   Member : in String) return String
         is (  full ("foo_wrap.c") & ":634:55: error: static assertion failed: ""swig4ada: \'" & Name & "\' is read as an address in "
             & "\'foo_c.page." & Member & "\', and is no handle of that size: show the tool the definition of the type.""");

         function Getter (Member : in String) return String
         is (  "extern void * ada_member_foo_c_page_" & Member & " (struct page * object)" & LF
             & "{"                                                                            & LF
             & "  return (void *) &object->" & Member & ";"                                   & LF
             & "}"                                                                            & LF);

         Both : constant String := Held ("Hidden", "h") & LF & Held ("Hidden", "g");
         Own  : constant String := "Add %ignore page::h; (swig4ada took its Hidden for a handle, and only the header which defines that could show it what it is)|";
         All2 : constant String := "Leave out all 2 members of types which swig4ada took for handles, and which only their headers could show it|";
      begin
         make ("foo_wrap.c",   "#include ""foo.h""" & LF & Getter ("h") & Getter ("g")
                             & "extern void * ada_member_foo_c_page_other (struct page * object);" & LF);

         check (Labels (Fixes (Held ("Hidden", "h"))),                                    Own);
         check (Labels (Fixes (Held ("Hidden", "h"), Besides => Both)),                   Own & All2);
         check (Labels (Fixes (Held ("Hidden", "h"), Text => Plain & "%ignore page::h;" & LF)),
                  "Add %ignore h; (swig4ada took its Hidden for a handle, and only the header which defines that could show it what it is; "
                & "SWIG knows a member of a structure which only a typedef names by its name alone, so every such name is left out)|");     -- Where that did not leave it out,
         check (Labels (Fixes (Held ("Hidden", "h"), Text => Plain & "%ignore page::h;" & LF & "%ignore h;" & LF)),   "");     -- and not again,
         check (Labels (Fixes (Held ("Hidden", "x"))),                                    "");     -- nor without such a function, as of a variable,
         check (Labels (Fixes (Held ("Hidden", "other"))),                                "");     -- or of one with no body,
         check (Labels (Fixes (Held ("u32", "h"))),                                       Label ("u32"));     -- nor of a type which declarations show.
         check (to_String (Fixes (Held ("Hidden", "h")).first_Element.Pieces (1).Text),   "%ignore page::h;" & LF & LF);

         make ("foo.i", Plain);
         the_Fix := sure_Fix (Both, Within => to_Context (full ("foo.i"), "", Messages => Both),
                                    Text   => Plain);
         check (to_String (the_Fix.Label) & '|',       All2);     -- Fix all leaves them out, as nothing else mends them.
         check (to_String (the_Fix.Pieces (1).Text),   "%ignore page::g;" & LF & "%ignore page::h;" & LF & LF);

         -- SWIG knows a member of a structure which only a typedef names, which has no tag, by its
         -- name alone, as php's zend_random_bytes_insecure_state, of 'typedef union { ... }', and
         -- in C the wrapper names a structure by its typedef, though it has a tag, which SWIG knows
         -- it by. In C++ the wrapper names it by its tag, but by its typedef where it has none,
         -- so the name alone is offered once the interface file has the first.
         --
         make ("foo_wrap.c",   "extern void * ada_member_foo_c_state_t_align (state_t * object)" & LF
                             & "{"                                                                & LF
                             & "  return (void *) &object->align;"                                & LF
                             & "}"                                                                & LF);
         check (Labels (Fixes (  full ("foo_wrap.c") & ":603:55: error: static assertion failed: ""swig4ada: \'max_align_t\' is read as "
                               & "an address in \'foo_c.state_t.align\', and is no handle of that size: show the tool the definition of the type.""")),
                  "Add %ignore align; (swig4ada took its max_align_t for a handle, and only the header which defines that could show it what it is; "
                & "SWIG knows a member of a structure which only a typedef names by its name alone, so every such name is left out)|");

         make ("foo_wrap.cxx",   "extern void * ada_member_foo_c_Anon_mu (geo::Anon * object)" & LF
                               & "{"                                                          & LF
                               & "  return (void *) &object->mu;"                             & LF
                               & "}"                                                          & LF);
         declare
            Anon  : constant String :=   "foo_wrap.cxx:452:95: error: static assertion failed: swig4ada: 'absl::Mutex' is read as an address in "
                                       & "'foo_c.Anon.mu', and is no handle of that size: show the tool the definition of the type.";
            Why   : constant String := "(swig4ada took its absl::Mutex for a handle, and only the header which defines that could show it what it is";
         begin
            check (Labels (Fixes (Anon, Options => "-c++")),   "Add %ignore geo::Anon::mu; " & Why & ")|");
            check (Labels (Fixes (Anon, Options => "-c++",
                                        Text    => Plain & "%ignore geo::Anon::mu;" & LF)),
                     "Add %ignore mu; " & Why
                   & "; SWIG knows a member of a structure which only a typedef names by its name alone, so every such name is left out)|");
            check (Labels (Fixes (Anon, Options => "-c++",
                                        Text    => Plain & "%ignore geo::Anon::mu;" & LF & "%ignore mu;" & LF)),
                   "");     -- Nothing more.
         end;
      end;
   end Handles_Test;



   procedure Definitions_Test
   --
   -- A class which the wrapper uses whole, which the headers but declare, as MLIR's Value.h
   -- returns the mlir::StringAttr of IR/Attributes.h's 'class StringAttr;', is had by including
   -- in the code the header of the library's tree which defines it, the nearest to that of the
   -- declaration which g++ tells of, else to the header which the interface file binds. Where
   -- none does, the function which C++ is to define by it, which a header requires it at, is
   -- left out.
   --
   is
      Text : constant String :=   "%module foo_c"                         & LF
                                & LF
                                & "%{"                                    & LF
                                & "#include ""dt/include/geo/use.h"""     & LF
                                & "%}"                                    & LF
                                & LF
                                & "%include ""dt/include/geo/use.h"""     & LF;

      Options : constant String := "-c++ -I" & full ("dt/include");

      function Error (Message : in String) return String
      is (full ("foo_wrap.cxx") & ":10:3: error: " & Message);

      Shape : constant String := Error ("return type 'class geo::Shape' is incomplete");
      Note  : constant String := full ("dt/include/geo/fwd.h") & ":1:23: note: forward declaration of 'class geo::Shape'";
      Attr  : constant String := Error ("aggregate 'geo::Attr arg1' has incomplete type and cannot be defined");

      function Fixes_of (Message : in String;   Options : in String := Definitions_Test.Options;
                                                Text    : in String := Definitions_Test.Text) return Vector
      is (Fixes (Message, Options => Options, Besides => Note, Text => Text));

      function Labels_of (Message : in String;   Options : in String := Definitions_Test.Options;
                                                 Text    : in String := Definitions_Test.Text) return String
      is (Labels (Fixes_of (Message, Options, Text)));

      function Label (Include : in String;   Class : in String) return String
      is ("Add #include " & Include & " to the code, which defines " & Class & ", which the headers but declare, and the wrapper uses whole");

      the_Fix : Item;
   begin
      make ("dt/include/geo/fwd.h",           "namespace geo { class Shape; class Attr; class Far; template <class T> class Tmpl; class Copied; }");
      make ("dt/include/geo/use.h",           "#include ""fwd.h""" & LF & "namespace geo { Shape make (); }");
      make ("dt/include/geo/shape.h",         "namespace geo {" & LF & "class Shape" & LF & "{" & LF & "public: int n;" & LF & "};" & LF & "}");
      make ("dt/include/old/shape.h",         "namespace old { class Shape { public: int n; }; }");     -- Of another scope.
      make ("dt/include/geo/attrs.h.inc",     "namespace geo {" & LF & "class Attr : public Base {" & LF & "};" & LF & "}");
      make ("dt/include/geo/attrs.h",         "#define GET_CLASSES" & LF & "#include ""geo/attrs.h.inc""");
      make ("dt/include/x/far.h",             "namespace geo { class Far final { }; }");     -- Two which are as near,
      make ("dt/include/y/far.h",             "namespace geo { class Far final { }; }");     -- of which none is taken.
      make ("dt/include/z/tmpl_nmt_132.hpp",  "namespace geo { template <class T> class Tmpl { T t; }; }");     -- Two as near, but one
      make ("dt/include/z/tmpl.hpp",          "namespace geo { template <class T> class Tmpl { T t; }; }");     -- named after the class.
      make ("dt/include/geo/defs.h",                       "namespace geo { class Copied final { }; }");     -- And a copy of it below
      make ("dt/include/geo/_virtual/defs/geo/defs.h",     "namespace geo { class Copied final { }; }");     -- the folder, as Bazel's.

      check (Labels_of (Shape),   Label ("<geo/shape.h>", "geo::Shape") & "|");
      check (to_String (Fixes_of (Shape).first_Element.Pieces (1).Text),   "#include <geo/shape.h>" & LF);
      check (Fixes_of (Shape).first_Element.Pieces (1).Line'Image,          " 5");     -- After the last '#include' of the code.

      check (Labels_of (Attr),   Label ("<geo/attrs.h>", "geo::Attr") & "|");     -- By the header which includes a file which is not one, from that which the interface file binds.
      check (Labels_of (Error ("invalid use of incomplete type 'class geo::Tmpl<int>'")),   Label ("<z/tmpl.hpp>", "geo::Tmpl") & "|");
      check (Labels_of (Shape, Options => "-c++"),   Label ("<dt/include/geo/shape.h>", "geo::Shape") & "|");     -- From the folder of the interface file, which Compile gives,
      declare
         Other : constant String := full ("other/foo_wrap.cxx") & ":10:3: error: return type 'class geo::Shape' is incomplete";
      begin
         make  ("other/foo.i", Text);
         check (Labels (Fixes_for (Other, Within => to_Context (full ("other/foo.i"), "-c++", Messages => Other & LF & Note),
                                          Text   => Text)),
                Label ("""" & full ("dt/include/geo/shape.h") & """", "geo::Shape") & "|");     -- else by its full name, where no folder finds it.
      end;

      check (Labels_of (Error ("return type 'class geo::Copied' is incomplete")),   Label ("<geo/defs.h>", "geo::Copied") & "|");     -- Not its copy.
      check (Labels_of (Error ("return type 'class geo::Far' is incomplete")),    "");     -- Not where two are as near,
      check (Labels_of (Error ("return type 'class geo::Gone' is incomplete")),   "");     -- nor where none defines it,
      check (Labels_of (Error ("return type 'class old::Gone' is incomplete")),   "");
      check (Labels_of (Shape, Options => "-I" & full ("dt/include")),            "");     -- nor in C,
      check (Labels (Fixes (full ("dt/include/geo/use.h") & ":2:3: error: return type 'class geo::Shape' is incomplete",
                            Options => Options, Text => Text)),                   "");     -- nor of an error in a header,
      check (Labels_of (Shape, Text => "%module foo_c" & LF & "%{" & LF & "#include <geo/shape.h>" & LF & "%}" & LF & Text),
                                                                                   "");     -- nor where the code includes it.
      declare
         Here : constant String := "foo_wrap.cxx:385:87:   required from here";
         Deep : constant String := "/usr/include/c++/16/type_traits:1236:25: error: invalid use of incomplete type 'class geo::Shape'";
      begin
         make ("foo.i", Text);
         check (Labels (Fixes_for (Deep, Within => to_Context (full ("foo.i"), Options, Messages => Here & LF & Deep & LF & Note),
                                         Text   => Text)),
                Label ("<geo/shape.h>", "geo::Shape") & "|");     -- Of an instance which the wrapper requires, told at its template,
         check (Labels (Fixes_for (Deep, Within => to_Context (full ("foo.i"), Options, Messages => Deep & LF & Note),
                                         Text   => Text)),
                "");                                              -- but not of one which it does not.
      end;

      declare     -- Of an instance which a header requires, where the wrapper uses what it defines, as MLIR's OperationState.
         Here : constant String := full ("dt/include/geo/use.h") & ":2:3:   required from here";
         Deep : constant String := "/usr/include/c++/16/bits/unique_ptr.h:90:23: error: invalid application of 'sizeof' to incomplete type 'geo::Shape'";
      begin
         make ("foo.i", Text);
         check (Labels (Fixes_for (Deep, Within => to_Context (full ("foo.i"), Options, Messages => Here & LF & Deep & LF & Note),
                                         Text   => Text)),
                Label ("<geo/shape.h>", "geo::Shape") & "|");
      end;

      declare     -- Where no header defines it, the function which C++ is to define by it, which a header requires it at, as grpc's WorkSerializer.
         Deep : constant String := "/usr/include/x/orphanable.h:60:8: error: invalid use of incomplete type 'class geo::Ser::Impl'";

         function Here (Line : in Positive) return String
         is (full ("dt/include/geo/ser.h") & ":" & ada.Strings.Fixed.trim (Line'Image, ada.Strings.Left) & ":3:   required from here");

         function Labels_at (Line : in Positive) return String
         is (Labels (Fixes_for (Deep, Within => to_Context (full ("foo.i"), Options, Messages => Here (Line) & LF & Deep),
                                      Text   => Text)));

         function Label (Name : in String) return String
         is ("Add %ignore " & Name & "; (its definition, which C++ makes, needs geo::Ser::Impl, which no header of the library defines)|");

      begin
         make ("dt/include/geo/ser.h",   "namespace geo {"                         & LF     -- 1
                                       & "class Ser"                               & LF
                                       & "{"                                       & LF
                                       & "public:"                                 & LF
                                       & "  Ser (int n);"                          & LF     -- 5
                                       & "  ~Ser () = default;"                    & LF
                                       & "  Ser (Ser &&  other) noexcept = default;" & LF
                                       & "  Ser& operator= (Ser&&) noexcept"       & LF
                                       & "      = default;"                        & LF
                                       & "  void run ();"                          & LF     -- 10
                                       & "  class Impl;"                           & LF
                                       & "};"                                      & LF
                                       & "}");
         make ("foo.i", Text);

         check (Labels_at (7),    Label ("geo::Ser::Ser (Ser && other)"));     -- With its parameters, as the header has them, but its blanks.
         check (Labels_at (8),    Label ("geo::Ser::operator= (Ser&&)"));
         check (Labels_at (9),    Label ("geo::Ser::operator= (Ser&&)"));      -- Of a line which goes on from the first.
         check (Labels_at (6),    "");     -- Not a destructor, which the class is bound with,
         check (Labels_at (10),   "");     -- nor what C++ is not to define,
         check (Labels_at (5),    "");
         check (Labels (Fixes_for (Deep, Within => to_Context (full ("foo.i"), Options, Messages => Deep), Text => Text)),
                "");     -- Nor where nothing requires it.
         check (Labels (Fixes_for (Deep, Within => to_Context (full ("foo.i"), Options, Messages => Here (7) & LF & Deep),
                                         Text   => Text & "%ignore geo::Ser::Ser (Ser && other);" & LF)),
                "");     -- Nor where the interface file has it.

         the_Fix := sure_Fix (Here (7) & LF & Deep,
                              Within => to_Context (full ("foo.i"), Options, Messages => Here (7) & LF & Deep),
                              Text   => Text);
         check (to_String (the_Fix.Label),   "Add %ignore geo::Ser::Ser (Ser && other); (its definition, which C++ makes, needs geo::Ser::Impl, which no header of the library defines)");
      end;

      make ("foo.i", Text);
      the_Fix := sure_Fix (Shape & LF & Note & LF & Attr,
                           Within => to_Context (full ("foo.i"), Options, Messages => Shape & LF & Note & LF & Attr),
                           Text   => Text);
      check (to_String (the_Fix.Label),   Label ("<geo/shape.h>", "geo::Shape") & LF & Label ("<geo/attrs.h>", "geo::Attr"));
      check (the_Fix.Pieces.Length'Image,   " 2");
   end Definitions_Test;



   procedure Declarers_Test
   --
   -- A name which a header of C++ uses without including the header of its library which
   -- defines it, as g++ tells at the header, as boost asio's detail/reactive_socket_recvfrom_op.hpp
   -- uses the socket_base of socket_base.hpp, is had by including that header in the code,
   -- ahead of the headers.
   --
   is
      Text : constant String :=   "%module foo_c"                  & LF
                                & LF
                                & "%{"                             & LF
                                & "#include <net/detail/op.h>"     & LF
                                & "%}"                             & LF
                                & LF
                                & "%include <net/detail/op.h>"     & LF;

      Options : constant String := "-c++ -I" & full ("dd/include");

      function Error (Line : in Positive;   Message : in String;   File : in String := "dd/include/net/detail/op.h") return String
      is (full (File) & ":" & ada.Strings.fixed.trim (Line'Image, ada.Strings.Left) & ":3: error: " & Message);

      function Labels_of (Message : in String;   Options : in String := Declarers_Test.Options;
                                                 Text    : in String := Declarers_Test.Text) return String
      is (Labels (Fixes (Message, Options => Options, Text => Text)));

      function Label (Include : in String;   Name : in String) return String
      is ("Add #include " & Include & " to the code, ahead of the headers, which use " & Name & " without including its header|");

      Socket  : constant String := Error (5, "'socket_base' has not been declared");
      the_Fix : Item;
   begin
      make ("dd/include/net/detail/op.h",   "namespace net {"             & LF     -- 1
                                          & "namespace detail {"          & LF
                                          & "class op"                    & LF
                                          & "{"                           & LF
                                          & "  socket_base::flags f;"     & LF     -- 5
                                          & "  string_view s;"            & LF
                                          & "  gone g;"                   & LF
                                          & "};"                          & LF
                                          & "#ifdef NEVER"                & LF
                                          & "class here { };"             & LF     -- 10
                                          & "#endif"                      & LF
                                          & "}"                           & LF
                                          & "}");
      make ("dd/include/net/socket_base.h",   "namespace net {" & LF & "class socket_base" & LF & "{" & LF & "public: typedef int flags;" & LF & "};" & LF & "}");
      make ("dd/include/net/fwd.h",           "namespace net { class socket_base; class gone; }");     -- Only declared, which does not count.
      make ("dd/include/net/string.h",        "namespace net { using string_view = const char *; }");     -- An alias,
      make ("dd/include/net/reserved.h",      "namespace net { using __string_view = const char *; namespace _Impl { typedef int string_view; } }");
      make ("dd/include/net/old/string.h",    "namespace old { using string_view = const char *; }");     -- not one of another scope.
      make ("dd/include/net/traits.h",        "#define NET_NAMESPACE_BEGIN namespace net {" & LF & "NET_NAMESPACE_BEGIN" & LF & "typedef int traits_t;" & LF & "}");
      make ("dd/include/base/remove.h",       "namespace base { template <class T> struct remove_cv { typedef T type; }; }");

      check (Labels_of (Socket),   Label ("<net/socket_base.h>", "socket_base"));     -- In the scopes of the declaration of the line, the innermost first.
      check (to_String (Fixes (Socket, Options => Options, Text => Text).first_Element.Pieces (1).Text),   "#include <net/socket_base.h>" & LF);
      check (Fixes (Socket, Options => Options, Text => Text).first_Element.Pieces (1).Line'Image,          " 4");     -- Ahead of the first '#include' of the code.

      check (Labels_of (Error (6, "'string_view' does not name a type")),   Label ("<net/string.h>", "string_view"));
      check (Labels_of (Error (6, "'remove_cv' in namespace 'base' does not name a template type")),   Label ("<base/remove.h>", "base::remove_cv"));     -- In the scope which g++ tells,
      check (Labels_of (Error (6, "'traits_t' in namespace 'net' does not name a type")),             Label ("<net/traits.h>", "net::traits_t"));     -- which a macro may open.
      check (Labels_of (Error (7, "'gone' does not name a type")),                                     "");     -- Not where none defines it,
      check (Labels_of (Error (10, "'here' does not name a type")),                                    "");     -- nor where the header itself does,
      check (Labels_of (Error (6, "'__string_view' does not name a type")),                            "");     -- nor of a name reserved to the compiler,
      check (Labels_of (Error (6, "'string_view' is not a member of 'net::_Impl'")),                   "");
      check (Labels_of (Error (6, "'string_view' does not name a type", File => "foo_wrap.cxx")),   "");     -- nor of the wrapper,
      check (Labels_of (Socket, Text => "%module foo_c" & LF & "%{" & LF & "#include <net/socket_base.h>" & LF & "%}" & LF & Text),
                                                                                                        "");     -- nor where the code includes it.
      make ("foo.i", Text);
      the_Fix := sure_Fix (Socket, Within => to_Context (full ("foo.i"), Options, Messages => Socket), Text => Text);
      check (to_String (the_Fix.Label) & "|",   Label ("<net/socket_base.h>", "socket_base"));     -- Fix all makes it.
   end Declarers_Test;



   procedure Filters_Test
   --
   -- A warning of a class which swig4ada turns off by a '%warnfilter' of the class which it
   -- names, since 352cecb8: its 864 of a virtual function which C++ may call still by the table
   -- of a base which no type of Ada replaces, and its 861 of the constructors which that loses.
   -- Nothing in an interface file mends either, so the filter is offered, ahead of the headers,
   -- as that of a warning 865 is, but not by Fix all, as it but hides what Ada loses. That of the
   -- 861 may turn off too an 861 of a member, which swig4ada gives as it binds them, so its label
   -- says so. The other 864, of a 'ret' typemap of a function, names no class, and is offered
   -- nothing. Each is offered only where swig4ada turns it off so, as it is asked by a probe, of
   -- which a script stands in for it here: swig4ada 1.0.0 gives that 861 in the same words, and
   -- its filter does not turn it off.
   --
   is
      function Unrelayed (Class : in String;   Place : in String := "foo.h:8";
                                               May   : in Boolean := False) return String
      is (  Place & ": Warning 864: Where a type which is derived from class '" & Class & "' in Ada overrides the virtual function "
          & "'many', C++ " & (if May then "may call" else "calls") & " the function of the class still by the table of virtual "
          & "functions of its base class 'geo::Second', which no type of Ada replaces, as "
          & (if May then "class 'geo::Second' declares a function of its name which takes as many parameters, and which it may override."
                    else "it takes any number of arguments ('...'), which cannot be given on."));

      Unmade : constant String :=   "foo.h:11: Warning 861: Unable to bind the constructors of class 'geo::Abs', as its pure virtual "
                                  & "function 'more' is called by the table of virtual functions of its base class 'geo::Driven', which "
                                  & "no type of Ada replaces: no type which is derived from the class in Ada can define it.";

      function Label (Class : in String) return String
      is (  "Add %warnfilter (864) " & Class & "; ahead of the headers, which turns off each warning 864 of " & Class
          & ", where no type of Ada is to override the functions which they tell of|");

      function Labels_of (Message : in String;   Text : in String := Plain) return String
      is (Labels (Fixes (Message, Options => "-c++", Text => Text)));

      function sure_Label (Message : in String) return String
      is
      begin
         make ("foo.i", Plain);
         return to_String (sure_Fix (Message, Within => to_Context (full ("foo.i"), "-c++", Messages => Message),
                                              Text   => Plain).Label);
      end sure_Label;

      Filtered : unbounded_String;     -- The interface file with the filter of 'geo::Odd'.
      the_Fix  : Item;


      procedure stand_in (Folder : in String;   Script : in String)
      --
      -- The Script is run for swig4ada, first on the PATH, which it asks of its filters.
      --
      is
      begin
         make (Folder & "/swig4ada", "#!/bin/sh" & LF & Script & LF);
         GNAT.OS_Lib.set_Executable (full (Folder & "/swig4ada"));
         ada.Environment_Variables.set ("PATH", full (Folder) & ":" & to_String (prior_Path));
      end stand_in;

   begin
      stand_in ("filtering", "exit 0");     -- As swig4ada 1.1.0, whose filters leave nothing to say of the probe.
      make ("foo.h",   "namespace geo {"                                                                          & LF
                     & "struct First  { virtual ~First ();  virtual int a () const; };"                           & LF
                     & "struct Second { virtual ~Second (); virtual int many (int n, ...) const; };"              & LF
                     & "struct Driven { virtual ~Driven (); virtual int more (int n, ...) const = 0; };"          & LF
                     & "template <class T> struct Odd : First, Second { int many (int n, ...) const override; };" & LF
                     & "struct Outer { struct Inner : First, Second { int many (int n, ...) const override; }; };" & LF
                     & "struct Abs : First, Driven {};"                                                           & LF
                     & "}"                                                                                        & LF);

      check (Labels_of (Unrelayed ("geo::Odd")),                              Label ("geo::Odd"));
      check (Labels_of (Unrelayed ("geo::Odd", May => True)),                 Label ("geo::Odd"));                             -- Of either wording,
      check (Labels_of (Unrelayed ("geo::Outer::Inner", Place => "foo.h:6")), Label ("geo::Outer::Inner"));                    -- of a nested class in full,
      check (Labels_of (Unrelayed ("geo::Odd<(int)>",   Place => "foo.i:7")), Label ("geo::Odd<int>"));                        -- of an instance of a template as C++ writes it,
      check (Labels_of (Unrelayed ("geo::Odd<(int,std::vector<(int)>)>")),    Label ("geo::Odd<int, std::vector<int>>"));     -- which swig4ada takes.

      check (Labels_of (  "foo.h:6: Warning 864: Where a type which is derived from class 'geo::Gone' in Ada overrides the virtual function "
                        & "'many', C++ calls the function of the class still by the table of virtual functions of its base class 'geo::Second', "
                        & "which no type of Ada replaces, as no class of C++ can be derived from class 'geo::Gone', whose destructor is deleted."),
             Label ("geo::Gone"));     -- Of a reason which names the class again.

      check (Labels_of (Unmade),   "Add %warnfilter (861) geo::Abs; ahead of the headers, where Ada is to make no geo::Abs, nor derive a type from it (it may turn off too "
                                 & "an 861 of a member of the class, which swig4ada gives as it binds them)|");

      check (Labels_of (  "foo.h:2: Warning 864: The 'ret' typemap of the function 'make' is not written, as its result is constructed in "
                        & "the object of the caller."),
             "");     -- Nothing, of a warning which names no class.

      the_Fix  := Fixes (Unrelayed ("geo::Odd"), Options => "-c++").first_Element;
      Filtered := to_unbounded_String (applied (the_Fix, Plain));
      check (to_String (Filtered),   Head & "%warnfilter (864) geo::Odd;" & LF & LF & "%include ""foo.h""" & LF);     -- A paragraph of its own, ahead of the headers.

      check (Labels_of (Unrelayed ("geo::Odd"),          Text => to_String (Filtered)),   "");                              -- Nothing, once the interface file has it,
      check (Labels_of (Unrelayed ("geo::Outer::Inner"), Text => to_String (Filtered)),   Label ("geo::Outer::Inner"));     -- but of another class.

      check (sure_Label (Unrelayed ("geo::Odd")),   "");     -- Not by Fix all, as the binding builds without it.
      check (sure_Label (Unmade),                   "");

      -- As swig4ada 1.0.0, whose filter of a class does not turn off the 861 of its constructors,
      -- which it gives in the same words, and which gives no 864 of a virtual function.
      --
      stand_in ("older",   "echo ""probe.h:5: Warning 861: Unable to bind the constructors of class 'Unmade', as its pure virtual "
                         & "function 'more' is called by the table of virtual functions of its base class 'Driven', which no type "
                         & "of Ada replaces: no type which is derived from the class in Ada can define it."" >&2" & LF
                         & "exit 0");
      check (Labels_of (Unmade),                  "");
      check (Labels_of (Unrelayed ("geo::Odd")),  Label ("geo::Odd"));

      stand_in ("failing", "exit 1");     -- Nor where it can not be asked.
      check (Labels_of (Unmade),                  "");
      check (Labels_of (Unrelayed ("geo::Odd")),  "");
   end Filters_Test;



   procedure Adjusted_Test
   --
   -- An override which returns a class derived from what the function which it overrides
   -- returns, where swig4ada can not tell whether C++ adjusts the result, as the interface does
   -- not show the class ahead of it (its warning 862), is had by an '%import' of the header
   -- which defines the class, ahead of that of the override, so that swig4ada knows its bases.
   --
   is
      Text : constant String :=   "%module foo_c"              & LF
                                & LF
                                & "%{"                         & LF
                                & "#include ""ad/lamp.h"""     & LF
                                & "%}"                         & LF
                                & LF
                                & "%include ""ad/flare.h"""    & LF
                                & "%include ""ad/lamp.h"""     & LF;

      function Warning (Class : in String;   Place : in String := "ad/lamp.h") return String
      is (  Place & ":4: Warning 862: The virtual function 'lit' of class 'geo::Lens' returns a '" & Class & "', where the function "
          & "which it overrides returns a 'geo::Flare': whether C++ must adjust that result, and so gives the function a place of "
          & "its own among the virtual functions of its class, is not known, as the interface does not show class '" & Class
          & "' ahead of it. It is taken to have none: if it has one, a call of a virtual function which is declared after it "
          & "reaches another function.");

      function Labels_of (Message : in String;   Options : in String := "-c++";
                                                 Text    : in String := Adjusted_Test.Text) return String
      is (Labels (Fixes (Message, Options => Options, Text => Text)));

      function Label (Class : in String) return String
      is (  "Add %import ""ad/glint.h"" ahead of lamp.h, which defines " & Class
          & ", so that swig4ada knows its bases, and the place of lit among the virtual functions of geo::Lens|");

      the_Fixes : Vector;
   begin
      make ("ad/flare.h",   "namespace geo { struct Other { virtual ~Other (); }; struct Flare { virtual ~Flare (); }; }");
      make ("ad/glint.h",   "#include ""flare.h""" & LF & "namespace geo { struct Glint : Other, Flare { int shine; }; }");
      make ("ad/old.h",     "#include ""flare.h""" & LF & "namespace old { struct Shine : geo::Other, geo::Flare { }; }");
      make ("ad/other.h",   "#include ""lamp.h""");     -- Which the interface file does not include.
      make ("ad/lamp.h",    "#include ""glint.h"""                                            & LF
                          & "namespace geo {"                                                 & LF
                          & "class Lamp { public: virtual Flare *lit (); };"                  & LF
                          & "class Lens : public Lamp { public: Glint *lit () override; };"   & LF
                          & "}");

      the_Fixes := Fixes (Warning ("Glint"), Options => "-c++", Text => Text);
      check (Labels (the_Fixes),   Label ("Glint"));
      check (to_String (the_Fixes.first_Element.Pieces (1).Text),   "%import ""ad/glint.h""" & LF);
      check (the_Fixes.first_Element.Pieces (1).Line'Image,          " 8");     -- Ahead of the header of the override.

      check (Labels_of (Warning ("geo::Glint")),     Label ("geo::Glint"));       -- With its scopes, as after a declaration of it,
      check (Labels_of (Warning ("::geo::Glint")),   Label ("::geo::Glint"));     -- or from the global one.

      check (Labels_of (Warning ("Shine")),                         "");     -- Not where the scopes of the override's class have none of the name,
      check (Labels_of (Warning ("Gone")),                          "");     -- nor where no header defines it,
      check (Labels_of (Warning ("Glint", Place => "ad/other.h")),  "");     -- nor where the interface file does not include the header of the warning,
      check (Labels_of (Warning ("Glint"), Text => Text & "%include ""ad/glint.h""" & LF),
                                                                    "");     -- nor where it includes that of the class, as an '%import' ahead would leave out what that binds.

      make ("foo.i", Text);
      check (to_String (sure_Fix (Warning ("Glint"), Within => to_Context (full ("foo.i"), "-c++", Messages => Warning ("Glint")),
                                                      Text   => Text).Label),
             "");     -- The binding builds without it, so Fix all does not make it.
   end Adjusted_Test;



   procedure Standards_Test
   --
   -- A name of the C or C++ library which a header uses without including its header, as gcc's
   -- note after its error tells, as boost compute's parameter_cache.hpp does std::map, is had by
   -- including that header in the code, ahead of the headers.
   --
   is
      Text : constant String :=   "%module foo_c"         & LF
                                & LF
                                & "%{"                    & LF
                                & "#include ""use.h"""    & LF
                                & "#include ""more.h"""   & LF
                                & "%}"                    & LF
                                & LF
                                & "%include ""use.h"""    & LF;

      Error : constant String := full ("use.h") & ":3:10: error: 'map' in namespace 'std' does not name a template type";
      Note  : constant String := full ("use.h") & ":3:5: note: 'std::map' is defined in header '<map>'; this is probably fixable by adding '#include <map>'";
      Label : constant String := "Add #include <map> to the code, ahead of the headers, which use std::map without including it";

      function Fixes_of (Messages : in String;   Message : in String := Error;
                                                 Options : in String := "-c++";
                                                 Text    : in String := Standards_Test.Text) return Vector
      is
      begin
         make ("foo.i", Text);
         return Fixes_for (Message, Within => to_Context (full ("foo.i"), Options, Messages => Messages), Text => Text);
      end Fixes_of;

      function Labels_of (Messages : in String;   Message : in String := Error;
                                                  Options : in String := "-c++";
                                                  Text    : in String := Standards_Test.Text) return String
      is (Labels (Fixes_of (Messages, Message, Options, Text)));

      the_Fix : Item;
   begin
      make ("use.h",  "#include <string>" & LF & "struct Use {" & LF & "    std::map<int, int> m;" & LF & "};");
      make ("more.h", "");

      check (Labels_of (Error & LF & Note),   Label & "|");
      check (to_String (Fixes_of (Error & LF & Note).first_Element.Pieces (1).Text),   "#include <map>" & LF);
      check (Fixes_of (Error & LF & Note).first_Element.Pieces (1).Line'Image,          " 4");     -- Ahead of the first '#include' of the code,
      check (to_String (Fixes_of (Error & LF & Note, Text => "%module foo_c" & LF & "%include ""use.h""" & LF).first_Element.Pieces (1).Text),
             "%{" & LF & "#include <map>" & LF & "%}" & LF);                                       -- else in a block of its own.

      declare
         C_Error : constant String := full ("use.h") & ":2:1: error: unknown type name 'uint64_t'";
         C_Note  : constant String :=   full ("use.h") & ":1:1: note: 'uint64_t' is defined in header '<stdint.h>'; this is probably fixable by "
                                      & "adding '#include <stdint.h>'";
      begin
         check (Labels_of (C_Error & LF & C_Note, Message => C_Error, Options => ""),     -- In C too.
                "Add #include <stdint.h> to the code, ahead of the headers, which use uint64_t without including it|");
      end;

      declare
         Wrapper_Error : constant String := full ("foo_wrap.cxx") & ":3:10: error: 'map' in namespace 'std' does not name a template type";
         Wrapper_Note  : constant String := full ("foo_wrap.cxx") & ":3:5: note: 'std::map' is defined in header '<map>'; this is probably fixable by adding '#include <map>'";
         Other_Note    : constant String := full ("more.h") & ":3:5: note: 'std::map' is defined in header '<map>'; this is probably fixable by adding '#include <map>'";
      begin
         check (Labels_of (Wrapper_Error & LF & Wrapper_Note, Message => Wrapper_Error),   "");     -- Not of the wrapper, whose includes are swig4ada's,
         check (Labels_of (Error & LF & Other_Note),                                         "");     -- nor of a note of another file,
         check (Labels_of (Note & LF & Error),                                               "");     -- nor of one ahead of the error,
         check (Labels_of (Error & LF & Note, Text => "%{" & LF & "#include <map>" & LF & "%}" & LF & Text),
                "");     -- nor where the code includes the header.
      end;

      make ("foo.i", Text);
      the_Fix := sure_Fix (Error & LF & Note,
                           Within => to_Context (full ("foo.i"), "-c++", Messages => Error & LF & Note),
                           Text   => Text);
      check (to_String (the_Fix.Label),   Label);
   end Standards_Test;



   procedure Renamed_Test
   --
   -- A call of the wrapper which a macro of the headers of the name makes one of another
   -- function, whose parameters differ, as ncurses' cursesw.h defines curses.h's addchstr as
   -- its own CUR_addchstr, is had by undefining the macro after the headers.
   --
   is
      Text : constant String :=   "%module foo_c"         & LF
                                & LF
                                & "%{"                    & LF
                                & "#include ""ren.h"""    & LF
                                & "%}"                    & LF
                                & LF
                                & "%include ""ren.h"""    & LF;

      Wrapper : constant String :=   "int x;"                                                & LF
                                   & "  result = (int)addstr((unsigned int const *)arg1);"   & LF     -- 2
                                   & "  result = (int)other((char *)arg1);"                  & LF
                                   & "  result = (int)CUR_addstr(arg1);"                     & LF;

      function Error (Line : in Positive) return String
      is (full ("foo_wrap.cxx") & ":" & ada.Strings.Fixed.trim (Line'Image, ada.Strings.Left)
          & ":26: error: invalid conversion from 'const unsigned int*' to 'chtype*' {aka 'unsigned int*'} [-fpermissive]");

      Note  : constant String := full ("ren.h") & ":4:36: note: initializing argument 1 of 'int CUR_addstr(chtype*)'";
      Label : constant String :=   "Add #undef addstr to the code, after the headers, whose macro of it calls CUR_addstr, whose parameters are not "
                                 & "those of its declaration";

      function Fixes_of (Messages : in String;   Message : in String := Error (2);
                                                 Text    : in String := Renamed_Test.Text) return Vector
      is
      begin
         make ("foo.i", Text);
         return Fixes_for (Message, Within => to_Context (full ("foo.i"), "-c++", Messages => Messages), Text => Text);
      end Fixes_of;

      function Labels_of (Messages : in String;   Message : in String := Error (2);
                                                  Text    : in String := Renamed_Test.Text) return String
      is (Labels (Fixes_of (Messages, Message, Text)));

      the_Fix : Item;
   begin
      make ("ren.h",          "typedef unsigned int chtype;"                                     & LF
                            & "int addstr (const chtype *s);"                                    & LF
                            & "#define UNDEF(name) CUR_ ##name"                                  & LF
                            & "inline int UNDEF(addstr) (chtype *s) { return addstr (s); }"      & LF
                            & "#define addstr UNDEF(addstr)"                                     & LF
                            & "int other (char *s);"                                             & LF);
      make ("foo_wrap.cxx",   Wrapper);

      check (Labels_of (Error (2) & LF & Note),   Label & "|");
      check (to_String (Fixes_of (Error (2) & LF & Note).first_Element.Pieces (1).Text),   "#undef addstr" & LF);
      check (Fixes_of (Error (2) & LF & Note).first_Element.Pieces (1).Line'Image,          " 5");     -- After the last '#include' of the code.

      check (Labels_of (Error (3) & LF & Note, Message => Error (3)),   "");     -- Not of a call of what no macro is,
      check (Labels_of (Error (4) & LF & Note, Message => Error (4)),   "");     -- nor of one of the function which the note tells of,
      check (Labels_of (Error (2)),                                       "");     -- nor without the note,
      check (Labels_of (Error (2) & LF & Note, Text => Text & "%{" & LF & "#undef addstr" & LF & "%}" & LF),
             "");     -- nor where the code undefines it.

      make ("foo.i", Text);
      the_Fix := sure_Fix (Error (2) & LF & Note,
                           Within => to_Context (full ("foo.i"), "-c++", Messages => Error (2) & LF & Note),
                           Text   => Text);
      check (to_String (the_Fix.Label),   Label);
   end Renamed_Test;



   procedure same_Profiles_Test
   --
   -- A function which swig4ada leaves out, as Ada can not tell it from another of its name, is
   -- offered a '%rename' which binds it by a name of its own, which names it as the header
   -- declares it, with its default arguments, as from where its declaration begins; and, where
   -- there are more, all of them, as one. Not a constructor, nor in C.
   --
   is
      Ending : constant String := ", as Ada cannot tell it from another of its name.";

      the_ToProto : constant String := "foo.h:6: Warning 861: Unable to bind the function 'ToProto' of class 'Shape'"   & Ending;
      the_Info    : constant String := "foo.h:6: Warning 861: Unable to bind the function 'ToProto' of class 'Info'"    & Ending;     -- Which forwards Shape's by its 'operator->'.
      the_made    : constant String := "foo.h:10: Warning 861: Unable to bind the function 'made' of class 'Shape'"     & Ending;     -- At the '}' of its definition.
      made_too    : constant String := "foo.h:11: Warning 861: Unable to bind the function 'made' of class 'Shape'"     & Ending;
      the_put     : constant String := "foo.h:13: Warning 861: Unable to bind the virtual function 'put' of class 'Shape'"
                                       & Ending & " 'unbound_virtual_1' holds its place.";
      the_Copy    : constant String := "foo.h:15: Warning 861: Unable to bind the function 'construct' of class 'Shape'" & Ending;
      the_fill    : constant String := "foo.h:19: Warning 861: Unable to bind the function 'fill'"                       & Ending;

      All_of      : constant String := the_ToProto & LF & the_made & LF & the_put & LF & the_Copy & LF & the_fill;

      Own_of      : constant String := " (which binds it by a name of its own)";


      function Labels_of (Message : in String;   Besides : in String := "";
                                                 Text    : in String := Plain;
                                                 Options : in String := "-c++") return String
      is (Labels (Fixes (Message, Options => Options, Besides => Besides, Text => Text)));

   begin
      make ("foo.h",   "namespace geo {"                                     & LF     --  1
                     & "struct Proto { Proto (const Proto& p); ~Proto (); };" & LF     --  2
                     & "class Shape {"                                       & LF     --  3
                     & "public:"                                             & LF     --  4
                     & "   void ToProto (Proto& p) const;"                  & LF     --  5
                     & "   Proto ToProto () const;"                          & LF     --  6
                     & "   void made (Proto* p, int n = 1) const;"          & LF     --  7
                     & "   Proto made (int n = 1) const {"                  & LF     --  8
                     & "      return Proto (n);"                             & LF     --  9
                     & "   }"                                                & LF     -- 10
                     & "   void made (const char* s);"                       & LF     -- 11
                     & "   virtual void put (Proto* p);"                    & LF     -- 12
                     & "   virtual Proto put ();"                            & LF     -- 13
                     & "   Shape (Shape&& s);"                               & LF     -- 14
                     & "   Shape (const Shape& s);"                          & LF     -- 15
                     & "};"                                                  & LF     -- 16
                     & "}"                                                   & LF     -- 17
                     & "void fill (geo::Proto& p);"                          & LF     -- 18
                     & "geo::Proto fill (int a = 1);"                        & LF);   -- 19

      check (Labels_of (the_ToProto),   "Add %rename (ToProto_2) geo::Shape::ToProto () const;" & Own_of & "|"
                                      & "Add %warnfilter (861) geo::Shape::ToProto () const;|");

      check (Labels_of (the_made),   "Add %rename (made_2) geo::Shape::made (int n = 1) const;" & Own_of & "|"     -- Not that of line 11, which is nearer.
                                   & "Add %warnfilter (861) geo::Shape::made (int n = 1) const;|");

      check (Labels_of (the_put),   "Add %rename (put_2) geo::Shape::put ();" & Own_of & "|"
                                  & "Add %warnfilter (861) geo::Shape::put ();|");

      check (Labels_of (the_fill),   "Add %rename (fill_2) ::fill (int a = 1);" & Own_of & "|"
                                   & "Add %ignore ::fill (int a = 1);|");

      check (Labels_of (the_Copy),   "");     -- A constructor, which a rename leaves 'construct'.

      -- All of them, as one.
      --
      check (Labels_of (the_ToProto, Besides => All_of),   "Add %rename (ToProto_2) geo::Shape::ToProto () const;" & Own_of & "|"
                                                         & "Rename all 4 functions which Ada can not tell from another of their name|"
                                                         & "Add %warnfilter (861) geo::Shape::ToProto () const;|");
      check (Labels_of (the_Copy, Besides => All_of),   "Rename all 4 functions which Ada can not tell from another of their name|");

      check (applied (Fixes (the_ToProto, Options => "-c++", Besides => All_of) (2), Plain),
               Head
             & "%rename (ToProto_2) geo::Shape::ToProto () const;" & LF
             & "%rename (made_2) geo::Shape::made (int n = 1) const;" & LF
             & "%rename (put_2) geo::Shape::put ();" & LF
             & "%rename (fill_2) ::fill (int a = 1);" & LF
             & LF
             & "%include ""foo.h""" & LF);

      -- One name each, in its scope, the least which the interface file and the others leave.
      --
      check (Labels_of (the_made, Text => Head & "%rename (made_2) geo::Shape::made (const char* s);" & LF & "%include ""foo.h""" & LF),
               "Add %rename (made_3) geo::Shape::made (int n = 1) const;" & Own_of & "|"
             & "Add %warnfilter (861) geo::Shape::made (int n = 1) const;|");

      check (applied (Fixes (the_made, Options => "-c++", Besides => made_too) (2), Plain),
               Head
             & "%rename (made_2) geo::Shape::made (int n = 1) const;" & LF
             & "%rename (made_3) geo::Shape::made (const char* s);" & LF
             & LF
             & "%include ""foo.h""" & LF);

      -- A class which forwards the function of another, at its line, has the same.
      --
      check (Labels_of (the_Info, Besides => the_ToProto),   "Add %rename (ToProto_2) geo::Shape::ToProto () const;" & Own_of & "|"
                                                           & "Add %warnfilter (861) geo::Shape::ToProto () const;|");

      -- Nothing of what the interface file renames already, but by another directive.
      --
      check (Labels_of (the_ToProto, Text => Head & "%rename (ToProto_made) geo::Shape::ToProto () const;" & LF & "%include ""foo.h""" & LF),
             "Add %warnfilter (861) geo::Shape::ToProto () const;|");

      check (Labels_of (the_ToProto, Text => Head & "%feature (""kept"") geo::Shape::ToProto () const;" & LF & "%include ""foo.h""" & LF),
               "Add %rename (ToProto_2) geo::Shape::ToProto () const;" & Own_of & "|"
             & "Add %warnfilter (861) geo::Shape::ToProto () const;|");

      -- C has but one function of a name.
      --
      make ("foo.h",   "struct Proto { int n; };"  & LF
                     & "int fill (int a);"         & LF
                     & "int fill (struct Proto p);" & LF);

      check (Labels_of ("foo.h:3: Warning 861: Unable to bind the function 'fill'" & Ending, Options => ""),
             "Add %ignore fill;|");
   end same_Profiles_Test;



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

      -- A function which Ada can not override, as it takes or returns a type which the interface
      -- file alone declares, as a fix declares one, is bound, and Ada calls it: to show swig4ada
      -- the definition of the type is what would let Ada override it (swig4ada e7064965).
      --
      make ("foo.h",   "#include ""handle.h"""                                     & LF
                     & "class Watcher { public: virtual Handle seen (Handle h); };" & LF);
      make ("handle.h", "class Handle;");

      check (Labels (Fixes (  "foo.h:2: Warning 861: Unable to let Ada override the function 'seen' of class 'Watcher', as it "
                            & "returns or takes a type which the interface file alone declares.",
                            Options => "-c++",
                            Text    => Head & "%feature (""director"") Watcher;" & LF & "class Handle;" & LF & "%include ""foo.h""")),
             "");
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
   --
   -- A script stands in for swig4ada, which knows no '-platform-macros'; the tests never run
   -- the real swig4ada.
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
      T.set_Name ("Fix Tests");

      Framework.add_test_Routine (T, library_Files_Test   'Access, "library Files Test");
      Framework.add_test_Routine (T, Types_Test           'Access, "Types Test");
      Framework.add_test_Routine (T, all_Types_Test       'Access, "all Types Test");
      Framework.add_test_Routine (T, unsafe_Types_Test    'Access, "unsafe Types Test");
      Framework.add_test_Routine (T, Namespaces_Test      'Access, "Namespaces Test");
      Framework.add_test_Routine (T, Instances_Test       'Access, "Instances Test");
      Framework.add_test_Routine (T, instance_Places_Test 'Access, "instance Places Test");
      Framework.add_test_Routine (T, Bases_Test           'Access, "Bases Test");
      Framework.add_test_Routine (T, Strings_Test         'Access, "Strings Test");
      Framework.add_test_Routine (T, Modules_Test         'Access, "Modules Test");
      Framework.add_test_Routine (T, Ignores_Test         'Access, "Ignores Test");
      Framework.add_test_Routine (T, Links_Test           'Access, "Links Test");
      Framework.add_test_Routine (T, Linking_Test         'Access, "Linking Test");
      Framework.add_test_Routine (T, all_Links_Test       'Access, "all Links Test");
      Framework.add_test_Routine (T, Users_Test           'Access, "Users Test");
      Framework.add_test_Routine (T, Hidden_Test          'Access, "Hidden Test");
      Framework.add_test_Routine (T, Stopped_Test         'Access, "Stopped Test");
      Framework.add_test_Routine (T, sure_Fix_Test        'Access, "sure Fix Test");
      Framework.add_test_Routine (T, Folders_Test         'Access, "Folders Test");
      Framework.add_test_Routine (T, left_Bodies_Test     'Access, "left Bodies Test");
      Framework.add_test_Routine (T, no_Forms_Test        'Access, "no Forms Test");
      Framework.add_test_Routine (T, unsized_Enum_Test    'Access, "unsized Enum Test");
      Framework.add_test_Routine (T, Features_Test        'Access, "Features Test");
      Framework.add_test_Routine (T, Handles_Test         'Access, "Handles Test");
      Framework.add_test_Routine (T, Definitions_Test     'Access, "Definitions Test");
      Framework.add_test_Routine (T, Declarers_Test       'Access, "Declarers Test");
      Framework.add_test_Routine (T, Filters_Test         'Access, "Filters Test");
      Framework.add_test_Routine (T, Adjusted_Test        'Access, "Adjusted Test");
      Framework.add_test_Routine (T, Standards_Test       'Access, "Standards Test");
      Framework.add_test_Routine (T, Renamed_Test         'Access, "Renamed Test");
      Framework.add_test_Routine (T, same_Profiles_Test   'Access, "same Profiles Test");
      Framework.add_test_Routine (T, others_Test          'Access, "others Test");
      Framework.add_test_Routine (T, Places_Test          'Access, "Places Test");
      Framework.add_test_Routine (T, own_Declarations_Test'Access, "own Declarations Test");
   end initialize;


end swig4ada_GUI_Tests.Fix;
