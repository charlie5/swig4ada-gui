with
     swig4ada_GUI.Generator,
     swig4ada_GUI.Module,
     swig4ada_GUI.saved_Options,
     swig4ada_GUI.text_File,

     GNAT.Expect,
     GNAT.OS_Lib,

     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Containers.generic_Array_Sort,
     ada.Containers.indefinite_hashed_Maps,
     ada.Containers.indefinite_hashed_Sets,
     ada.Containers.indefinite_ordered_Maps,
     ada.Directories,
     ada.environment_Variables,
     ada.IO_Exceptions,
     ada.Strings.fixed,
     ada.Strings.Hash,
     ada.Strings.maps.constants,
     ada.unchecked_Deallocation;


package body swig4ada_GUI.Compiler
is
   use
        ada.Directories,
        ada.Strings.fixed,
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;

   package String_Sets is new ada.Containers.indefinite_hashed_Sets (String,
                                                                      ada.Strings.Hash,
                                                                      "=");


   function Words_of (Options : in String) return Filenames.Vector
   is
      the_Words : GNAT.OS_Lib.Argument_List := Generator.to_Arguments (Options);
      Result    : Filenames.Vector;
   begin
      for Each of the_Words
      loop
         Result.append (Each.all);
         GNAT.OS_Lib.free (Each);
      end loop;

      return Result;
   end Words_of;



   function Value_of (Option : in String;   Options : in String) return String
   --
   -- The argument which follows the Option, or "" when it is not there.
   --
   is
      the_Words : constant Filenames.Vector := Words_of (Options);
   begin
      for Each in the_Words.first_Index .. the_Words.last_Index - 1
      loop
         if the_Words (Each) = Option
         then
            return the_Words (Each + 1);
         end if;
      end loop;

      return "";
   end Value_of;



   function is_CPP (Options : in String) return Boolean
   is
   begin
      return Words_of (Options).contains ("-c++");
   end is_CPP;



   function wrapper_Name (Filename : in String;   Options : in String) return String
   is
      Folder : constant String := containing_Directory (Filename);
      Given  : constant String := Value_of ("-o", Options);
   begin
      if Given /= ""
      then
         return Filenames.absolute (Given, Folder);
      end if;

      return Folder & "/" & base_Name (Filename) & "_wrap." & (if is_CPP (Options) then "cxx" else "c");
   end wrapper_Name;



   function specs_Folder (Filename : in String;   Options : in String) return String
   is
      Folder : constant String := containing_Directory (Filename);
      Given  : constant String := Value_of ("-outdir", Options);
   begin
      if Given /= ""
      then   return Filenames.absolute (Given, Folder);
      else   return Folder;
      end if;
   end specs_Folder;



   spec_Prefix : constant String := "Creating package '";
   body_Prefix : constant String := "Creating package body '";     -- Which the other is not the start of.


   function Packages_in (Messages : in String;   Prefix : in String := spec_Prefix) return Filenames.Vector
   --
   -- The names of the files of the packages which the Messages tell of creating, less the
   -- '.ads', as swig4ada names them: in lower case, with a '-' for each '.'. With the Prefix
   -- of a body, of those whose bodies they tell of creating.
   --
   is
      use ada.Strings.maps;

      Result : Filenames.Vector;
      First  : Natural := Index (Messages, Prefix);
      Last   : Natural;
   begin
      while First /= 0
      loop
         First := First + Prefix'Length;
         Last  := Index (Messages, "'", From => First);

         exit when Last = 0;

         Filenames.add (translate (translate (Messages (First .. Last - 1), constants.lower_case_Map),
                                   to_Mapping (".", "-")),
                        To => Result);

         First := Index (Messages, Prefix, From => Last);
      end loop;

      return Result;
   end Packages_in;



   function created_Spec (Message : in String) return String
   is
      function begins_with (Prefix : in String) return Boolean
      is (         Message'Length >= Prefix'Length
          and then Message (Message'First .. Message'First + Prefix'Length - 1) = Prefix);     -- Not where it only names a package.

      is_Body : constant Boolean := begins_with (body_Prefix);
   begin
      if not (is_Body or else begins_with (spec_Prefix))
      then
         return "";
      end if;

      declare
         Packages : constant Filenames.Vector := Packages_in (Message, Prefix => (if is_Body then body_Prefix else spec_Prefix));
      begin
         return (if Packages.is_Empty or else Packages.first_Element = "" then ""
                                                                          else Packages.first_Element & (if is_Body then ".adb" else ".ads"));
      end;
   end created_Spec;



   function Specs_in (Folder   : in String;
                      Packages : in Filenames.Vector;
                      Since    : in ada.Calendar.Time) return Filenames.Vector
   is
      use type ada.Calendar.Time;

      package Sorting is new Filenames.Vectors.generic_Sorting;

      Result : Filenames.Vector;


      function is_Wanted (Unit : in String) return Boolean
      is
      begin
         for Each of Packages
         loop
            if        Unit = Each
              or else (         Unit'Length > Each'Length
                       and then Unit (Unit'First .. Unit'First + Each'Length) = Each & "-")
            then
               return True;
            end if;
         end loop;

         return False;
      end is_Wanted;


      procedure add (Found : in directory_Entry_Type)
      is
         Name : constant String := simple_Name (Found);
      begin
         if         is_Wanted (Name (Name'First .. Name'Last - 4))
           and then modification_Time (Found) >= Since - 1.0     -- Which is to the second.
         then
            Result.append (Name);
         end if;
      end add;

   begin
      if exists (Folder)
      then
         search (Folder, "*.ads", [ordinary_File => True, others => False], add'Access);
      end if;

      Sorting.sort (Result);
      return Result;
   end Specs_in;



   function Bodies_in (Folder   : in String;
                       Packages : in Filenames.Vector;
                       Since    : in ada.Calendar.Time) return Filenames.Vector
   --
   -- The simple names of the bodies of the Packages ('geo_c-circle.adb' of 'geo_c-circle') in
   -- the Folder, which have been written since the run began, sorted.
   --
   is
      use type ada.Calendar.Time;

      package Sorting is new Filenames.Vectors.generic_Sorting;

      Result : Filenames.Vector;
   begin
      for Each of Packages
      loop
         declare
            Name : constant String := Folder & "/" & Each & ".adb";
         begin
            if         Each /= ""
              and then exists (Name)
              and then kind   (Name) = ordinary_File
              and then modification_Time (Name) >= Since - 1.0     -- Which is to the second.
            then
               Filenames.add (Each & ".adb", To => Result);
            end if;
         end;
      end loop;

      Sorting.sort (Result);
      return Result;
   end Bodies_in;



   function left_Bodies_in (Folder : in String;   Specs  : in Filenames.Vector;
                                                  Bodies : in Filenames.Vector) return Filenames.Vector
   --
   -- The simple names of the bodies of the Specs in the Folder which are not among the Bodies,
   -- in the order of the Specs.
   --
   is
      Result : Filenames.Vector;
   begin
      for Each of Specs
      loop
         declare
            Name : constant String := Each (Each'First .. Each'Last - 4) & ".adb";     -- Less '.ads'.
         begin
            if         not Bodies.contains (Name)
              and then exists (Folder & "/" & Name)
              and then kind   (Folder & "/" & Name) = ordinary_File
            then
               Result.append (Name);
            end if;
         end;
      end loop;

      return Result;
   end left_Bodies_in;



   function written_Specs (Filename : in String;   Options  : in String;
                                                   Messages : in String;
                                                   Since    : in ada.Calendar.Time) return Filenames.Vector
   is
      Folder : constant String := specs_Folder (Filename, Options);
      Result :          Filenames.Vector;
   begin
      for Each of Specs_in (Folder, Packages_in (Messages), Since)
      loop
         Result.append (compose (Folder, Each));
      end loop;

      return Result;
   end written_Specs;



   function written_Bodies (Filename : in String;   Options  : in String;
                                                    Messages : in String;
                                                    Since    : in ada.Calendar.Time) return Filenames.Vector
   is
      Folder : constant String := specs_Folder (Filename, Options);
      Result :          Filenames.Vector;
   begin
      for Each of Bodies_in (Folder, Packages_in (Messages, Prefix => body_Prefix), Since)
      loop
         Result.append (compose (Folder, Each));
      end loop;

      return Result;
   end written_Bodies;



   function Imports_in (Folder : in String;   Specs : in Filenames.Vector) return Filenames.Vector
   --
   -- The symbols which the Specs import, each once, in the order found. swig4ada writes each
   -- import on a line of its own, with the symbol last ('pragma Import (C, f, "Ada_f");'), or
   -- by an aspect, which it writes on a line of its own too ('with Import, Convention => CPP,
   -- External_Name => "Ada_shop_Till_peek__SWIG_hidden_1";'), as it does an overload of a
   -- class which has virtual functions, an override which is hidden or ignored, and a class
   -- which has a static object of its own type. But
   -- 'unbound', by which it imports a virtual function which it does not bind, to hold its place
   -- ('unbound_virtual_1'): that must not be called, and nothing else of a program refers to
   -- the symbol, not even the dispatch table of a type which Ada derives from the class, so a
   -- program links without it, and only the check would want it.
   --
   is
      use
           ada.Strings.maps,
           ada.Strings.maps.constants;

      Identifier : constant Character_Set := alphanumeric_Set or to_Set ('_');

      Seen   : String_Sets.Set;
      Result : Filenames.Vector;


      procedure add (the_Line : in String)
      is
         Comment : constant Natural := Index (the_Line, "--");
         Line    : constant String  := (if Comment = 0 then the_Line else the_Line (the_Line'First .. Comment - 1));
         Lower   : constant String  := translate (Line, lower_case_Map);
         Last    : constant Natural := Index (Line, """", Going => ada.Strings.Backward);
         First   :          Natural;
      begin
         if        Last = 0
           or else (    Index (Lower, "pragma import (")          = 0
                    and Index (Lower, "pragma cpp_constructor (") = 0
                    and (   Index (Lower, "external_name") = 0
                         or Index (Lower, "import")        = 0))
         then
            return;
         end if;

         First := Index (Line (Line'First .. Last - 1), """", Going => ada.Strings.Backward);

         if First = 0
         then
            return;
         end if;

         declare
            Symbol : constant String := Line (First + 1 .. Last - 1);
         begin
            if         Symbol'Length > 0
              and then Symbol (Symbol'First) not in '0' .. '9'
              and then Index (Symbol, Identifier, Test => ada.Strings.Outside) = 0     -- As it is to be named in C.
              and then Symbol /= "unbound"
              and then not Seen.contains (Symbol)
            then
               Seen  .insert (Symbol);
               Result.append (Symbol);
            end if;
         end;
      end add;

   begin
      for Each of Specs
      loop
         declare
            Text  : constant String := text_File.load (Folder & "/" & Each);
            First :          Positive := Text'First;
            Last  :          Natural;
         begin
            while First <= Text'Last
            loop
               Last := Index (Text, [1 => LF], From => First);

               if Last = 0
               then
                  Last := Text'Last + 1;
               end if;

               add (Text (First .. Last - 1));
               First := Last + 1;
            end loop;
         end;
      end loop;

      return Result;
   end Imports_in;



   function module_Name (Text : in String) return String
   --
   -- That which the first '%module' of the Text, of an interface file, gives, else "".
   --
   is
      First : Positive := Text'First;
      Last  : Natural;
   begin
      while First <= Text'Last
      loop
         Last := Index (Text, [1 => LF], From => First);

         if Last = 0
         then
            Last := Text'Last + 1;
         end if;

         declare
            Name : constant String := Module.Name_in (Text (First .. Last - 1), "%module");
         begin
            if Name /= ""
            then
               return Name;
            end if;
         end;

         First := Last + 1;
      end loop;

      return "";
   end module_Name;



   function project_Name (Folder : in String;   Name : in String) return String
   --
   -- That of the project which builds the binding of the module of the Name, whose specs are
   -- in the Folder.
   --
   is
   begin
      return Folder & "/" & ada.Characters.handling.to_Lower (Name) & ".gpr";
   end project_Name;



   procedure find_Modules (Filename : in     String;
                           Text     : in     String;
                           Options  : in     String;
                           Folders  : in out Filenames.Vector;
                           Projects :    out Filenames.Vector)
   --
   -- Adds to the Folders where the specs of the modules which the interface file, of the Text,
   -- imports by their interface files are, found as swig4ada finds those: from its own folder,
   -- else from each '-I' folder. The Projects are those which build them, as binding_Project
   -- names them.
   --
   is
      Folder   : constant String := containing_Directory (Filename);

      Includes : Filenames.Vector;
      First    : Positive := Text'First;
      Last     : Natural;


      procedure add (Imported : in String)
      is
         procedure try (Candidate : in String)
         is
         begin
            if Filenames.is_Readable (Candidate)
            then
               declare
                  Specs : constant String := specs_Folder (Candidate, saved_Options.Options (of_File => Candidate));
                  Name  : constant String := module_Name  (text_File.load (Candidate));
               begin
                  Filenames.add (Specs, To => Folders);

                  if Name /= ""
                  then
                     Filenames.add (project_Name (Specs, Name), To => Projects);
                  end if;
               end;
            end if;
         end try;

      begin
         if Filenames.is_Readable (Filenames.absolute (Imported, Folder))
         then
            try (Filenames.absolute (Imported, Folder));
            return;
         end if;

         for Each of Includes
         loop
            if Filenames.is_Readable (Each & "/" & Imported)
            then
               try (Each & "/" & Imported);
               return;
            end if;
         end loop;
      end add;

   begin
      Projects.clear;

      for Each of Words_of (Options)
      loop
         if Each'Length > 2 and then Each (Each'First .. Each'First + 1) = "-I"
         then
            Includes.append (Filenames.absolute (Each (Each'First + 2 .. Each'Last), Folder));
         end if;
      end loop;

      while First <= Text'Last
      loop
         Last := Index (Text, [1 => LF], From => First);

         if Last = 0
         then
            Last := Text'Last + 1;
         end if;

         declare
            Imported : constant String := Module.Name_in (Text (First .. Last - 1), "%import");
         begin
            if         Imported'Length > 2
              and then Imported (Imported'Last - 1 .. Imported'Last) = ".i"
            then
               add (Imported);
            end if;
         end;

         First := Last + 1;
      end loop;
   end find_Modules;



   function withs_Strings (Folder : in String;   Specs : in Filenames.Vector) return Boolean
   --
   -- Whether any of the Specs, in the Folder, withs 'swig.std_Strings': by a line which begins
   -- with its 'with', as swig4ada writes it, not by the words of a comment, as '-comments' and
   -- '-doxygen' write those of the headers, which may say anything.
   --
   is
      use ada.Characters.handling;


      function withs (Line : in String;   Clause : in String) return Boolean
      is
         Last : constant Natural := Line'First + Clause'Length - 1;
      begin
         return     Line'Length > Clause'Length
           and then Line (Line'First .. Last) = Clause
           and then Line (Last + 1) in ';' | ' ' | ',';
      end withs;

   begin
      for Each of Specs
      loop
         declare
            Text  : constant String := text_File.load (Folder & "/" & Each);
            First :          Positive := Text'First;
            Last  :          Natural;
         begin
            while First <= Text'Last
            loop
               Last := Index (Text, [1 => LF], From => First);

               if Last = 0
               then
                  Last := Text'Last + 1;
               end if;

               declare
                  Line : constant String := to_Lower (trim (Text (First .. Last - 1), ada.Strings.Left));
               begin
                  if        withs (Line, "with swig.std_strings")
                    or else withs (Line, "private with swig.std_strings")
                  then
                     return True;
                  end if;
               end;

               First := Last + 1;
            end loop;
         end;
      end loop;

      return False;
   end withs_Strings;



   function is_Passed (Switch : in String) return Boolean
   --
   -- Whether the Switch, of the options of swig4ada, is one of a macro which the compilers are
   -- given as it is: a '-D', or a '-U' but of a macro which swig4ada defines whatever the
   -- options (Header.is_Own, '__cplusplus', '__STDC_VERSION__'), as gcc takes away by it
   -- '__cplusplus', '__STDC__' and '__STDC_VERSION__', which swig4ada keeps, so that the two
   -- would read the headers otherwise (swig4ada's round 20, reply 32).
   --
   is (         Switch'Length > 2
       and then (        Switch (Switch'First .. Switch'First + 1) = "-D"
                 or else (         Switch (Switch'First .. Switch'First + 1) = "-U"
                          and then not Header.is_Own (Switch (Switch'First + 2 .. Switch'Last))
                          and then Switch (Switch'First + 2 .. Switch'Last) not in "__cplusplus" | "__STDC_VERSION__")));



   function wrapper_Switches (Filename : in String;   Options : in String) return Filenames.Vector
   --
   -- Those which the compiler of the wrapper of the interface file is given, of the Options of
   -- swig4ada.
   --
   is
      Folder : constant String := containing_Directory (Filename);
      Result :          Filenames.Vector;
   begin
      for Each of Words_of (Options)
      loop
         if Each'Length > 2
         then
            if    Each (Each'First .. Each'First + 1) = "-I"
            then
               Result.append ("-I" & Filenames.absolute (Each (Each'First + 2 .. Each'Last), Folder));

            -- So with each '-D' and '-U', in their order, as gcc takes the later of a name, as
            -- swig4ada does since fb7e21e0, whose '-U' takes away a macro of its own tables too
            -- ('__SSE2__' of '-compiler-macros'), but those which swig4ada keeps (is_Passed).
            --
            elsif is_Passed (Each)
            then
               Result.append (Each);     -- As the headers are to be read as swig4ada read them.

            -- So with the standard of the language, but that of GNU, which the compiler has
            -- else: a strict standard turns off its own keywords, as 'typeof', which headers
            -- may use, and hides parts of glibc's. Only the version differs, as of '__cplusplus'.
            --
            elsif     Each'Length > 6
              and then Each (Each'First .. Each'First + 5) = "-std=c"
              and then Each /= "-std=c95"     -- Which gcc has by another name, and is its version in any case.
            then
               Result.append ("-std=gnu" & Each (Each'First + 6 .. Each'Last));
            end if;
         end if;
      end loop;

      Result.append ("-I" & Folder);     -- As where the wrapper is elsewhere ('-o').

      return Result;
   end wrapper_Switches;



   function to_Plan (Filename  : in String;
                     Options   : in String;
                     Messages  : in String;
                     Since     : in ada.Calendar.Time;
                     Support   : in String;
                     Libraries : in String) return Plan
   is
      Folder : constant String := containing_Directory (Filename);
      Result :          Plan;
      After  :          unbounded_String;     -- The switch before, when it is '-l' or '-L' alone, and its word is next.
   begin
      -- The linker is run in a folder of its own, so a relative path is taken from that of the
      -- interface file, as one of the options is.
      --
      for Each of Words_of (Libraries)
      loop
         if After = "-L"
         then
            Result.Libraries.append (Filenames.absolute (Each, Folder));

         elsif After = "-l"
         then
            Result.Libraries.append (Each);

         elsif Each'Length > 2 and then Each (Each'First .. Each'First + 1) = "-L"
         then
            Result.Libraries.append ("-L" & Filenames.absolute (Each (Each'First + 2 .. Each'Last), Folder));

         elsif Each (Each'First) = '-'
         then
            Result.Libraries.append (Each);

         elsif    Index (Each, "/") /= 0
           or else Index (Each, ".") /= 0     -- A file, as 'libfoo.a'.
         then
            Result.Libraries.append (Filenames.absolute (Each, Folder));

         else
            Result.Libraries.append ("-l" & Each);     -- A bare name.
         end if;

         After := to_unbounded_String (if Each = "-L" or Each = "-l" then Each else "");
      end loop;

      Result.Wrapper  := to_unbounded_String (wrapper_Name (Filename, Options));
      Result.is_CPP   := is_CPP (Options);
      Result.Switches := wrapper_Switches (Filename, Options);

      Filenames.add (specs_Folder (Filename, Options), To => Result.Folders);

      declare
         Text : constant String := text_File.load (Filename);
      begin
         find_Modules (Filename, Text, Options, Folders  => Result.Folders,
                                                Projects => Result.Projects);
         Result.Name := to_unbounded_String (module_Name (Text));
      end;

      Filenames.add (Support, To => Result.Folders);

      Result.Support      := to_unbounded_String (Support);
      Result.Crate        := Support /= "" and then Support = crate_Support;
      Result.Specs        := Specs_in      (specs_Folder (Filename, Options),
                                            Packages_in  (Messages),
                                            Since);
      Result.Bodies       := Bodies_in     (specs_Folder (Filename, Options),
                                            Packages_in  (Messages, Prefix => body_Prefix),
                                            Since);
      Result.left_Bodies  := left_Bodies_in (specs_Folder (Filename, Options), Result.Specs, Result.Bodies);
      Result.Imports      := Imports_in    (specs_Folder (Filename, Options), Result.Specs);
      Result.uses_Strings := withs_Strings (specs_Folder (Filename, Options), Result.Specs);
      Result.Checks       := check_Units_of (specs_Folder (Filename, Options), Result.Specs);
      return Result;
   end to_Plan;



   function Quoted (Text : in String) return String
   --
   -- As a string of a project.
   --
   is
      Result : unbounded_String;
   begin
      for Each of Text
      loop
         append (Result, (if Each = '"' then """""" else [1 => Each]));
      end loop;

      return '"' & to_String (Result) & '"';
   end Quoted;



   function project_Text (the_Plan : in Plan) return String
   is
      Folders : unbounded_String;
   begin
      for Each of the_Plan.Folders
      loop
         append (Folders, (if Folders = "" then "" else "," & LF & "                        ") & Quoted (Each));
      end loop;

      return   "project Check is"                                                                                  & LF
             & "   for Languages   use (""Ada"");"                                                                 & LF
             & "   for Source_Dirs use (" & to_String (Folders) & "," & LF
             & "                        ""."");"                                                                   & LF     -- That of the check units.
             & "   for Object_Dir  use ""objects"";"                                                               & LF
             &                                                                                                       LF
             & "   package Compiler is"                                                                            & LF
             & "      for Default_Switches (""Ada"") use (""-gnatc"", ""-gnat2022"", ""-gnatws"", ""-gnatef"");"   & LF
             & "   end Compiler;"                                                                                  & LF
             & "end Check;"                                                                                        & LF;
   end project_Text;



   function check_Units_of (Folder : in String;
                            Specs  : in Filenames.Vector;
                            Least  : in Positive := check_Size) return check_Units
   is
      use ada.Characters.handling;

      package Indices       is new ada.Containers.indefinite_hashed_Maps (String, Positive, ada.Strings.Hash, "=");
      package index_Vectors is new ada.Containers.Vectors (Positive, Positive);

      type Flags         is array (Positive range <>) of Boolean;
      type Flags_Pointer is access Flags;

      procedure free is new ada.unchecked_Deallocation (Flags, Flags_Pointer);

      Count  : constant Natural := Natural (Specs.Length);
      Blanks : constant ada.Strings.maps.Character_Set := ada.Strings.maps.to_Set (" " & ada.Characters.latin_1.HT
                                                                                       & ada.Characters.latin_1.CR
                                                                                       & LF);

      type Places is array (1 .. Count) of Natural;

      the_Specs   : Indices.Map;              -- Each, by the name of its package, in lower case.

      Needs       : index_Vectors.Vector;     -- Those which each spec withs, or is a child of, each's in turn,
      first_Need,                             -- from the first
      last_Need   : Places;                   -- to the last.

      Closure     : index_Vectors.Vector;     -- The closure of each spec, each's in turn,
      first_Item,                             -- from the first
      last_Item   : Places;                   -- to the last.


      function package_Name (Spec : in String) return String
      is
      begin
         return to_Lower (Translate (Spec (Spec'First .. Spec'Last - 4),     -- Less '.ads'.
                                     ada.Strings.maps.to_Mapping ("-", ".")));
      end package_Name;


      function begins (Text : in String;   Prefix : in String) return Boolean
      is
      begin
         return     Text'Length >= Prefix'Length
           and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix;
      end begins;


      procedure add_Need (Spec : in Positive;   Unit : in String)
      --
      -- The Unit, which the Spec needs analysed, and each of its parents, of those of the Specs.
      --
      is
      begin
         for Each in Unit'Range
         loop
            if        Each = Unit'Last
              or else Unit (Each + 1) = '.'
            then
               declare
                  Found : constant Indices.Cursor := the_Specs.find (Unit (Unit'First .. Each));
               begin
                  if         Indices.has_Element (Found)
                    and then Indices.Element (Found) /= Spec
                  then
                     Needs.append (Indices.Element (Found));
                  end if;
               end;
            end if;
         end loop;
      end add_Need;


      procedure read_Needs (Spec : in Positive)
      --
      -- Those of the Spec: its parents, and those which its context clauses name, read as text
      -- up to the line which begins the package, less comments, as a pretty printer may lay them
      -- out otherwise than swig4ada.
      --
      is
         Name : constant String  := Specs (Spec);
         Unit : constant String  := package_Name (Name);
         Dot  : constant Natural := Index (Unit, ".", going => ada.Strings.Backward);
      begin
         first_Need (Spec) := Natural (Needs.Length) + 1;

         if Dot /= 0
         then
            add_Need (Spec, Unit (Unit'First .. Dot - 1));
         end if;

         declare
            Text    : constant String := text_File.load (Folder & "/" & Name);
            Context : unbounded_String;     -- The context clauses, as one line.
            First   : Positive := Text'First;
            Last    : Natural;
         begin
            while First <= Text'Last
            loop
               Last := Index (Text, [1 => LF], From => First);

               if Last = 0
               then
                  Last := Text'Last + 1;
               end if;

               declare
                  Comment : constant Natural := Index (Text (First .. Last - 1), "--");
                  Line    : constant String  := to_Lower (trim (Text (First .. (if Comment = 0 then Last - 1 else Comment - 1)),
                                                                Blanks, Blanks));
               begin
                  exit when begins (Line, "package ")
                    or else begins (Line, "private package ")
                    or else begins (Line, "generic");

                  append (Context, Line & " ");
               end;

               First := Last + 1;
            end loop;

            declare
               Clauses : constant String := to_String (Context);
            begin
               First := Clauses'First;

               while First <= Clauses'Last
               loop
                  Last := Index (Clauses, ";", From => First);
                  exit when Last = 0;

                  declare
                     Clause : constant String := trim (Clauses (First .. Last - 1), Blanks, Blanks);
                     Names  :          Natural := 0;     -- Where the names of the units begin, of a 'with' or 'private with'.
                  begin
                     if begins (Clause, "with ")
                     then
                        Names := Clause'First + 5;

                     elsif begins (Clause, "private with ")
                     then
                        Names := Clause'First + 13;
                     end if;

                     while Names /= 0
                     loop
                        declare
                           Comma : constant Natural := Index (Clause, ",", From => Names);
                           Last  : constant Natural := (if Comma = 0 then Clause'Last else Comma - 1);
                        begin
                           add_Need (Spec, trim (Clause (Names .. Last), Blanks, Blanks));
                           Names := (if Comma = 0 or else Comma = Clause'Last then 0 else Comma + 1);
                        end;
                     end loop;
                  end;

                  First := Last + 1;
               end loop;
            end;
         end;

         last_Need (Spec) := Natural (Needs.Length);

      exception
         when ada.IO_Exceptions.name_Error
            | ada.IO_Exceptions.use_Error =>
            last_Need (Spec) := Natural (Needs.Length);     -- Taken to with nothing.
      end read_Needs;


      type Visit is (Unvisited, Open, Closed);

      State : array (1 .. Count) of Visit := [others => Unvisited];
      Next  : Places;                         -- The place, among the needs of an open spec, of the next to visit.
      Stamp : Places := [others => 0];        -- The latest spec whose closure has each.


      procedure close (Spec : in Positive)
      --
      -- Gathers its closure: itself and the closures of its needs, each spec once.
      --
      is
      begin
         first_Item (Spec) := Natural (Closure.Length) + 1;
         Closure.append (Spec);
         Stamp (Spec) := Spec;

         for Each in first_Need (Spec) .. last_Need (Spec)
         loop
            declare
               Need : constant Positive := Needs.Element (Each);
            begin
               if State (Need) = Closed     -- An open one is of a cycle, which the withs of Ada can not make.
               then
                  for Other in first_Item (Need) .. last_Item (Need)
                  loop
                     declare
                        Item : constant Positive := Closure.Element (Other);
                     begin
                        if Stamp (Item) /= Spec
                        then
                           Stamp (Item) := Spec;
                           Closure.append (Item);
                        end if;
                     end;
                  end loop;
               end if;
            end;
         end loop;

         last_Item (Spec) := Natural (Closure.Length);
         State     (Spec) := Closed;
      end close;


      function Size (Spec : in Positive) return Natural
      is
      begin
         return last_Item (Spec) - first_Item (Spec) + 1;
      end Size;


      function comes_First (Left, Right : in Positive) return Boolean
      --
      -- Whether the closure of the Left is larger, or as large, and it comes first of the Specs.
      --
      is
      begin
         return        Size (Left) > Size (Right)
           or else (    Size (Left) = Size (Right)
                    and then Left   < Right);
      end comes_First;


      type Order is array (Positive range <>) of Positive;

      procedure sort is new ada.Containers.generic_Array_Sort (Positive, Positive, Order, comes_First);

      the_Order : Order (1 .. Count);
      Stack     : index_Vectors.Vector;     -- The open specs.
      Largest   : Natural := 0;
      Members   : array (1 .. Count) of Flags_Pointer := [others => null];     -- Of each unit, the specs of its closure,
      Sizes     : Places := [others => 0];                                      -- and how many they are.
      Units     : Natural := 0;
      Unit_of   : Places;
      Result    : check_Units;
   begin
      for Each in 1 .. Count
      loop
         the_Specs.include (package_Name (Specs (Each)), Each);
      end loop;

      for Each in 1 .. Count
      loop
         read_Needs (Each);
      end loop;

      -- Each spec is closed after its needs, by a search of them in depth, in a stack of its
      -- own, as the chains of withs may be deep.
      --
      for Root in 1 .. Count
      loop
         if State (Root) = Unvisited
         then
            State (Root) := Open;
            Next  (Root) := first_Need (Root);
            Stack.append (Root);

            while not Stack.is_Empty
            loop
               declare
                  Top : constant Positive := Stack.last_Element;
               begin
                  if Next (Top) <= last_Need (Top)
                  then
                     declare
                        Need : constant Positive := Needs.Element (Next (Top));
                     begin
                        Next (Top) := Next (Top) + 1;

                        if State (Need) = Unvisited
                        then
                           State (Need) := Open;
                           Next  (Need) := first_Need (Need);
                           Stack.append (Need);
                        end if;
                     end;
                  else
                     close (Top);
                     Stack.delete_Last;
                  end if;
               end;
            end loop;
         end if;
      end loop;

      for Each in 1 .. Count
      loop
         the_Order (Each) := Each;
         Largest          := Natural'Max (Largest, Size (Each));
      end loop;

      sort (the_Order);

      declare
         Cap : constant Natural := Natural'Max (Largest, Least);
      begin
         for Spec of the_Order
         loop
            declare
               Best      : Natural := 0;
               best_Grow : Natural := 0;
            begin
               for Unit in 1 .. Units
               loop
                  declare
                     In_Unit : Flags renames Members (Unit).all;
                     Grow    : Natural := 0;     -- How many specs of its closure the unit lacks.
                  begin
                     for Each in first_Item (Spec) .. last_Item (Spec)
                     loop
                        if not In_Unit (Closure.Element (Each))
                        then
                           Grow := Grow + 1;
                        end if;
                     end loop;

                     if         Sizes (Unit) + Grow <= Cap
                       and then (        Best = 0
                                 or else Grow < best_Grow
                                 or else (Grow = best_Grow and then Sizes (Unit) < Sizes (Best)))
                     then
                        Best      := Unit;
                        best_Grow := Grow;
                     end if;
                  end;
               end loop;

               if Best = 0
               then
                  Units           := Units + 1;
                  Members (Units) := new Flags' (1 .. Count => False);
                  Best            := Units;
               end if;

               declare
                  In_Unit : Flags renames Members (Best).all;
               begin
                  for Each in first_Item (Spec) .. last_Item (Spec)
                  loop
                     declare
                        Item : constant Positive := Closure.Element (Each);
                     begin
                        if not In_Unit (Item)
                        then
                           In_Unit (Item) := True;
                           Sizes (Best)   := Sizes (Best) + 1;
                        end if;
                     end;
                  end loop;
               end;

               Unit_of (Spec) := Best;
            end;
         end loop;
      end;

      for Unit in 1 .. Units
      loop
         declare
            Names : Filenames.Vector;
         begin
            for Each in 1 .. Count
            loop
               if Unit_of (Each) = Unit
               then
                  Names.append (Specs (Each));
               end if;
            end loop;

            Result.append (Names);
            free (Members (Unit));
         end;
      end loop;

      return Result;
   end check_Units_of;



   function check_Count (the_Plan : in Plan) return Natural
   is
   begin
      return Natural (the_Plan.Checks.Length);
   end check_Count;



   function check_File (Unit : in Positive) return String
   is
   begin
      return check_Unit & "_" & trim (Unit'Image, ada.Strings.Left) & ".adb";
   end check_File;



   function check_Text (the_Plan : in Plan;   Unit : in Positive) return String
   is
      Name   : constant String  := check_File (Unit) (1 .. check_File (Unit)'Length - 4);     -- Less '.adb'.
      Result : unbounded_String;
   begin
      for Spec of the_Plan.Checks (Unit)
      loop
         declare
            package_Name : constant String := Translate (Spec (Spec'First .. Spec'Last - 4),     -- Less '.ads'.
                                                         ada.Strings.maps.to_Mapping ("-", "."));
         begin
            append (Result, "with " & package_Name & ";" & LF);
         end;
      end loop;

      return   to_String (Result)                                    & LF
             & "procedure " & Name & " is"                           & LF
             & "begin"                                               & LF
             & "   null;"                                            & LF
             & "end " & Name & ";"                                   & LF;
   end check_Text;



   function imports_Text (the_Plan : in Plan) return String
   is
      Declarations : unbounded_String;
      References   : unbounded_String;
   begin
      if the_Plan.Imports.is_Empty
      then
         return "";
      end if;

      for Each of the_Plan.Imports
      loop
         append (Declarations, "extern char " & Each & ";" & LF);     -- The type is not known, nor does it matter to the linker.
         append (References,   "   &" & Each & "," & LF);
      end loop;

      return   "/* Refers to each symbol which the specs of the binding import, so that the linker tells of any which is not there. */" & LF
             &                                                                                                                         LF
             & to_String (Declarations)
             &                                                                                                                         LF
             & "void *swig4ada_gui_imports[] ="                                                                                       & LF
             & "{"                                                                                                                     & LF
             & to_String (References)
             & "};"                                                                                                                    & LF;
   end imports_Text;



   Written_Mark : constant String := "-- Written by swig4ada-gui";     -- The start of each project which these write.

   Kinds : constant String := "(""static"", ""static-pic"", ""relocatable"")";     -- Those of a library.


   function List_of (Items : in Filenames.Vector;   Indent : in Positive) return String
   --
   -- The Items, each Quoted, as a list of a project, one to a line after the first, each of
   -- which is indented to the column Indent.
   --
   is
      Result : unbounded_String;
   begin
      for Each of Items
      loop
         append (Result, (if Result = "" then "" else "," & LF & (Indent - 1) * ' ') & Quoted (Each));
      end loop;

      return "(" & to_String (Result) & ")";
   end List_of;



   function support_Within (Folder : in String) return String
   is
   begin
      if Folder = ""
      then
         return "";
      end if;

      for Each of Filenames.Vector' ([Folder,
                                     Folder & "/swig4ada_support/source",
                                     Folder & "/source"])
      loop
         if exists (Each & "/swig.ads")
         then
            return Each;
         end if;
      end loop;

      return "";
   end support_Within;



   function crate_Support return String
   is
      Variable : constant String := "SWIG4ADA_SUPPORT_ALIRE_PREFIX";
      Crate    : constant String := (if ada.environment_Variables.exists (Variable) then ada.environment_Variables.Value (Variable)
                                                                                 else "");
   begin
      if         Crate /= ""
        and then exists (Crate & "/swig4ada_support.gpr")
        and then exists (Crate & "/source/swig.ads")
      then
         return Crate & "/source";
      end if;

      return "";
   end crate_Support;



   function binding_Project (the_Plan : in Plan) return String
   is
   begin
      if        the_Plan.Name = ""
        or else the_Plan.Folders.is_Empty
      then
         return "";
      end if;

      return project_Name (the_Plan.Folders.first_Element, to_String (the_Plan.Name));
   end binding_Project;



   function binding_Project_Text (the_Plan : in Plan;   Folder : in String) return String
   is
      use ada.Characters.handling;

      Name     : constant String := to_String (the_Plan.Name);
      Lower    : constant String := to_Lower (Name);
      Wrapper  : constant String := to_String (the_Plan.Wrapper);
      Language : constant String := (if the_Plan.is_CPP then "C++" else "C");
      Suffix   : constant String := (if Index (simple_Name (Wrapper), ".") = 0 then ""
                                     else Wrapper (Index (Wrapper, ".", Going => ada.Strings.Backward) .. Wrapper'Last));
      Kind     : constant String := (if the_Plan.Crate then """static"""     -- As the crate's project is no library.
                                                       else "swig4ada_GUI_Support.Kind");
      kind_Dir : constant String := (if the_Plan.Crate then "static/"        -- That of the Kind, in those of the objects and the library.
                                                       else """ & swig4ada_GUI_Support.Kind & ""/");

      Withs    : unbounded_String;
      Sources  : Filenames.Vector;
      Folders  : Filenames.Vector := ["."];
      Switches : Filenames.Vector := ["-w"];     -- As those of a file which swig4ada wrote are of no use to its user.
      Linking  : unbounded_String;
   begin
      if the_Plan.Crate
      then
         append (Withs, "with ""swig4ada_support"";" & LF);     -- The crate's, which has 'swig.std_Strings' too.
      else
         append (Withs, "with " & Quoted (Folder & "/swig4ada_gui_support.gpr") & ";" & LF);

         if the_Plan.uses_Strings
         then
            append (Withs, "with " & Quoted (Folder & "/swig4ada_gui_strings.gpr") & ";" & LF);
         end if;
      end if;

      for Each of the_Plan.Projects
      loop
         append (Withs, "with " & Quoted (Each) & ";" & LF);
      end loop;

      if containing_Directory (Wrapper) /= the_Plan.Folders.first_Element
      then
         Folders.append (containing_Directory (Wrapper));     -- After its own, as gprbuild takes the first of two files of one name.
      end if;

      Sources.append (simple_Name (Wrapper));
      Sources.append (the_Plan.Specs);
      Sources.append (the_Plan.Bodies);     -- As a spec of a form needs its body ('-thicken').

      if the_Plan.is_CPP
      then
         Switches.append ("-fno-access-control");     -- As the manual says, for members which are not public.
      end if;

      Switches.append (the_Plan.Switches);

      if the_Plan.Crate
      then
         Linking := to_unbounded_String (if the_Plan.Libraries.is_Empty
                                         then   "-- It builds the binding as a static library, for the project of a program to 'with'. The"   & LF
                                              & "-- binding was checked without its libraries, so that project must give them, else give them" & LF
                                              & "-- beside Compile, and this is written with them."                                           & LF
                                         else   "-- It builds the binding as a static library, for the project of a program to 'with', which" & LF
                                              & "-- is then linked with the libraries which the binding was checked with."                    & LF);
         append (Linking,   "--"                                                                                                & LF
                          & "-- Its support packages are those of the crate 'swig4ada_support' of Alire, on which the"        & LF
                          & "-- program's crate depends too, and whose 'Swig4ada_Support_Cpp_Exceptions' it sets to ""yes""" & LF
                          & "-- where the binding was made with '-cpp-exceptions'. Their project is no library, which that"   & LF
                          & "-- of a shared library may not with, so the library is static."                                  & LF);

      elsif the_Plan.Libraries.is_Empty
      then
         Linking := to_unbounded_String (  "-- It builds the binding as a library, for the project of a program to 'with'. The binding was"  & LF
                                         & "-- checked without its libraries, so that project must give them, else give them beside"         & LF
                                         & "-- Compile, and this is written with them. The library is static, but where LIBRARY_TYPE is"     & LF
                                         & "-- 'relocatable' or 'static-pic'."                                                               & LF);
      else
         Linking := to_unbounded_String (  "-- It builds the binding as a library, for the project of a program to 'with', which is then"    & LF
                                         & "-- linked with the libraries which the binding was checked with. The library is static, but"     & LF
                                         & "-- where LIBRARY_TYPE is 'relocatable' or 'static-pic'."                                         & LF);
      end if;

      return   Written_Mark & " as the binding of '" & Name & "' compiles, and written again each time it does,"      & LF
             & "-- so a change to it is lost."                                                                              & LF
             & "--"                                                                                                         & LF
             & to_String (Linking)
             &                                                                                                                LF
             & to_String (Withs)
             &                                                                                                                LF
             & "library project " & Name & " is"                                                                            & LF
             &                                                                                                                LF
             & "   for Languages    use (""Ada"", """ & Language & """);"                                                   & LF
             & "   for Source_Dirs  use " & List_of (Folders, Indent => 26) & ";"                                           & LF
             & "   for Source_Files use " & List_of (Sources, Indent => 26) & ";"                                           & LF
             &                                                                                                                LF
             & "   for Library_Name use " & Quoted (Lower) & ";"                                                            & LF
             & "   for Library_Kind use " & Kind & ";"                                                                      & LF
             & "   for Object_Dir   use ""build/" & Lower & "/" & kind_Dir & "objects"";"                                   & LF
             & "   for Library_Dir  use ""build/" & Lower & "/" & kind_Dir & "lib"";"                                       & LF
             &                                                                                                                LF
             & (if Suffix = "" then ""
                else   "   package Naming is"                                                                               & LF
                     & "      for Body_Suffix (""" & Language & """) use " & Quoted (Suffix) & ";"                          & LF
                     & "   end Naming;"                                                                                     & LF
                     &                                                                                                        LF)
             & "   package Compiler is"                                                                                     & LF
             & "      for Default_Switches (""Ada"") use (""-gnat2022"", ""-gnatws"");"                                     & LF
             & "      for Default_Switches (" & Head ("""" & Language & """)", 6) & " use " & List_of (Switches, Indent => 41) & ";" & LF
             & "   end Compiler;"                                                                                           & LF
             &                                                                                                                LF
             & (if the_Plan.Libraries.is_Empty then ""
                else   "   package Linker is"                                                                               & LF
                     & "      for Linker_Options use " & List_of (the_Plan.Libraries, Indent => 31) & ";"                   & LF
                     & "   end Linker;"                                                                                     & LF
                     &                                                                                                        LF)
             & "end " & Name & ";"                                                                                          & LF;
   end binding_Project_Text;



   function is_Strings (Source : in String) return Boolean
   --
   -- Whether the Source is of 'swig.std_Strings'.
   --
   is
   begin
      return Source in "swig-std_strings.ads" | "swig-std_strings.adb";
   end is_Strings;



   function support_Sources (Folder : in String) return Filenames.Vector
   is
      package Sorting is new Filenames.Vectors.generic_Sorting;

      Result : Filenames.Vector;


      procedure add (Found : in directory_Entry_Type)
      is
         Name : constant String := simple_Name (Found);
      begin
         if        Name in "swig.ads" | "swig.adb"
           or else (         Name'Length > 9
                    and then Name (Name'First     .. Name'First + 4) = "swig-"
                    and then Name (Name'Last - 3  .. Name'Last)      in ".ads" | ".adb")
         then
            Result.append (Name);
         end if;
      end add;

   begin
      if exists (Folder)
      then
         search (Folder, "swig*.ad?", [ordinary_File => True, others => False], add'Access);
      end if;

      Sorting.sort (Result);
      return Result;
   end support_Sources;



   function support_Project_Text (Folder : in String;   Sources : in Filenames.Vector) return String
   is
      Own : Filenames.Vector;
   begin
      for Each of Sources
      loop
         if not is_Strings (Each)
         then
            Own.append (Each);
         end if;
      end loop;

      return   Written_Mark & " with the projects of the bindings which it writes, each of which withs it,"          & LF
             & "-- so a change to it is lost."                                                                              & LF
             & "--"                                                                                                         & LF
             & "-- It builds swig4ada's support packages, but 'swig.std_Strings', as a library: one for all the"           & LF
             & "-- bindings, as a program which uses two must have them once. The library is static, but where"            & LF
             & "-- LIBRARY_TYPE is 'relocatable' or 'static-pic', as is each binding's."                                    & LF
             &                                                                                                                LF
             & "-- It is named apart from the project of the crate 'swig4ada_support' of Alire, which has the"           & LF
             & "-- same packages, but is no library."                                                                       & LF
             &                                                                                                                LF
             & "library project swig4ada_GUI_Support is"                                                                    & LF
             &                                                                                                                LF
             & "   type Library_Kinds is " & Kinds & ";"                                                                    & LF
             & "   Kind : Library_Kinds := external (""LIBRARY_TYPE"", ""static"");"                                        & LF
             &                                                                                                                LF
             & "   for Languages    use (""Ada"");"                                                                         & LF
             & "   for Source_Dirs  use (" & Quoted (Folder) & ");"                                                         & LF
             & "   for Source_Files use " & List_of (Own, Indent => 26) & ";"                                               & LF
             &                                                                                                                LF
             & "   for Library_Name use ""swig4ada_gui_support"";"                                                          & LF
             & "   for Library_Kind use Kind;"                                                                              & LF
             & "   for Object_Dir   use ""build/swig4ada_gui_support/"" & Kind & ""/objects"";"                             & LF
             & "   for Library_Dir  use ""build/swig4ada_gui_support/"" & Kind & ""/lib"";"                                 & LF
             &                                                                                                                LF
             & "   package Compiler is"                                                                                     & LF
             & "      for Default_Switches (""Ada"") use (""-gnat2022"", ""-gnatws"");"                                     & LF
             & "   end Compiler;"                                                                                           & LF
             &                                                                                                                LF
             & "end swig4ada_GUI_Support;"                                                                                  & LF;
   end support_Project_Text;



   function strings_Project_Text (Folder : in String;   Sources : in Filenames.Vector) return String
   is
      Own : Filenames.Vector;
   begin
      for Each of Sources
      loop
         if is_Strings (Each)
         then
            Own.append (Each);
         end if;
      end loop;

      return   Written_Mark & " with the projects of the bindings which it writes, each of which withs it"           & LF
             & "-- where it uses 'std::string', so a change to it is lost."                                                 & LF
             & "--"                                                                                                         & LF
             & "-- It builds 'swig.std_Strings' as a library of its own, as it calls functions which only the wrapper"      & LF
             & "-- of a binding of C++ which uses 'std::string' has, so that a program which has none may be linked"        & LF
             & "-- with a shared library of the other support packages."                                                    & LF
             &                                                                                                                LF
             & "with ""swig4ada_gui_support"";"                                                                             & LF
             &                                                                                                                LF
             & "library project swig4ada_GUI_Strings is"                                                                    & LF
             &                                                                                                                LF
             & "   for Languages    use (""Ada"");"                                                                         & LF
             & "   for Source_Dirs  use (" & Quoted (Folder) & ");"                                                         & LF
             & "   for Source_Files use " & List_of (Own, Indent => 26) & ";"                                               & LF
             &                                                                                                                LF
             & "   for Library_Name use ""swig4ada_gui_strings"";"                                                          & LF
             & "   for Library_Kind use swig4ada_GUI_Support.Kind;"                                                         & LF
             & "   for Object_Dir   use ""build/swig4ada_gui_strings/"" & swig4ada_GUI_Support.Kind & ""/objects"";"        & LF
             & "   for Library_Dir  use ""build/swig4ada_gui_strings/"" & swig4ada_GUI_Support.Kind & ""/lib"";"            & LF
             &                                                                                                                LF
             & "   package Compiler renames swig4ada_GUI_Support.Compiler;"                                                 & LF
             &                                                                                                                LF
             & "end swig4ada_GUI_Strings;"                                                                                  & LF;
   end strings_Project_Text;



   function is_Written (Project : in String) return Boolean
   is
   begin
      return         Project'Length >= Written_Mark'Length
             and then Project (Project'First .. Project'First + Written_Mark'Length - 1) = Written_Mark;
   end is_Written;



   function write_Projects (the_Plan : in Plan;   Folder : in String) return Boolean
   is
      Project : constant String := binding_Project (the_Plan);
   begin
      if        Project = ""
        or else (         exists (Project)
                 and then not is_Written (text_File.load (Project)))
      then
         return False;
      end if;

      if not the_Plan.Crate     -- Whose project the binding's withs in place of these.
      then
         declare
            Support : constant String           := to_String (the_Plan.Support);
            Sources : constant Filenames.Vector := support_Sources (Support);
         begin
            create_Path    (Folder);
            text_File.save (Folder & "/swig4ada_gui_support.gpr", support_Project_Text (Support, Sources));

            if (for some Each of Sources => is_Strings (Each))
            then
               text_File.save (Folder & "/swig4ada_gui_strings.gpr", strings_Project_Text (Support, Sources));
            end if;
         end;
      end if;

      text_File.save (Project, binding_Project_Text (the_Plan, Folder));
      return True;
   end write_Projects;



   function Command (the_Plan : in Plan;   the_Step : in Step;
                                           Project  : in String) return String
   is
      use Generator;

      Compiler : constant String := (if the_Plan.is_CPP then "g++" else "gcc");
      Line     : unbounded_String;


      procedure add (Words : in Filenames.Vector)
      is
      begin
         for Each of Words
         loop
            append (Line, " " & to_Option (Each));
         end loop;
      end add;

   begin
      case the_Step
      is
         when compile_Wrapper =>
            Line := to_unbounded_String (  "env LC_ALL=C " & Compiler
                                         & (if the_Plan.is_CPP then " -fno-access-control" else "")     -- As the manual says, for members which are not public.
                                         & " -c -w -fPIC -fdiagnostics-plain-output");                   -- Position independent, as it is linked as a shared library.
            add    (the_Plan.Switches);
            append (Line, " " & to_Option (to_String (the_Plan.Wrapper)) & " -o wrapper.o");

         when compile_Imports =>
            if        the_Plan.Libraries.is_Empty
              or else the_Plan.Imports  .is_Empty
            then
               return "";
            end if;

            Line := to_unbounded_String ("env LC_ALL=C gcc -c -w imports.c -o imports.o");

         when link_Wrapper =>
            if the_Plan.Libraries.is_Empty
            then
               return "";
            end if;

            Line := to_unbounded_String (  "env LC_ALL=C " & Compiler & " -shared -Wl,--no-undefined -o wrapper.so wrapper.o"
                                         & (if the_Plan.Imports.is_Empty then "" else " imports.o"));
            add (the_Plan.Libraries);

         when compile_Specs =>
            if the_Plan.Specs.is_Empty
            then
               return "";
            end if;

            declare
               Units : unbounded_String;
            begin
               for Each in 1 .. check_Count (the_Plan)
               loop
                  append (Units, check_File (Each) & " ");
               end loop;

               -- The bodies too, as no unit withs a body, so that one left from an earlier run
               -- tells that its spec allows none, as the project of the binding would.
               --
               for Each of the_Plan.Bodies      loop   append (Units, to_Option (Each) & " ");   end loop;
               for Each of the_Plan.left_Bodies loop   append (Units, to_Option (Each) & " ");   end loop;

               Line := to_unbounded_String (  "sh -c 'out=$(env LC_ALL=C gprbuild -q -c -u -k -j0 -P ""$0"" " & to_String (Units) & "2>&1) && exit 0;"
                                            & " case $out in *" & check_Unit & "_*.adb:*) exec env LC_ALL=C gprbuild -q -c -u -k -j0 -P ""$0"" ""$@"";; esac;"
                                            & " printf ""%s\n"" ""$out""; exit 1' " & to_Option (Project));
            end;

            add (the_Plan.Specs);     -- For the compiler of each, and as the arguments of the shell ('$@').
            add (the_Plan.Bodies);
            add (the_Plan.left_Bodies);
      end case;

      return to_String (Line);
   end Command;



   function Errors_in (Output : in String;   Folder : in String) return String
   is
      Seen   : String_Sets.Set;
      Result : unbounded_String;
      First  : Positive := Output'First;
      Last   : Natural;


      procedure add (Line : in String)
      is
         use ada.Strings;

         Prefix : constant String := Folder & "/";
         Short  : constant String := (if         Line'Length > Prefix'Length
                                        and then Line (Line'First .. Line'First + Prefix'Length - 1) = Prefix
                                      then Line (Line'First + Prefix'Length .. Line'Last)
                                      else Line);
         Bare   : constant String := trim (Line, Both);
      begin
         if        Bare = ""
           or else Bare = "gprbuild: *** compilation phase failed"
           or else Bare = "collect2: error: ld returned 1 exit status"
           or else (         Bare'Length > 15
                    and then Bare (Bare'First .. Bare'First + 14) = "compilation of "
                    and then Bare (Bare'Last  - 6 .. Bare'Last)   = " failed")
           or else Seen.contains (Short)
         then
            return;
         end if;

         Seen.insert (Short);
         append (Result, Short & LF);
      end add;

   begin
      while First <= Output'Last
      loop
         Last := Index (Output, [1 => LF], From => First);

         if Last = 0
         then
            Last := Output'Last + 1;
         end if;

         add (Output (First .. Last - 1));
         First := Last + 1;
      end loop;

      return to_String (Result);
   end Errors_in;



   function error_Count (Errors : in String) return Natural
   is
   begin
      return count (Errors, ": error: ") + count (Errors, ": fatal error: ");
   end error_Count;



   function missing_Symbol (Line : in String) return String
   is
      Phrase : constant String  := "undefined reference to ";
      First  :          Natural := Index (Line, Phrase);
      Last   :          Natural := Line'Last;
   begin
      if First = 0
      then
         return "";
      end if;

      First := First + Phrase'Length;

      if First <= Last and then Line (First) in '`' | '''     -- Within quotes, as `foo' or 'foo'.
      then
         First := First + 1;
      end if;

      if First <= Last and then Line (Last) = '''
      then
         Last := Last - 1;
      end if;

      return Line (First .. Last);
   end missing_Symbol;



   function referring_Function (Line : in String) return String
   is
      Phrase : constant String  := "in function ";
      First  :          Natural := Index (Line, Phrase);
      Last   :          Natural := Line'Last;
   begin
      if First = 0
      then
         return "";
      end if;

      First := First + Phrase'Length;

      if First <= Last and then Line (First) in '`' | '''     -- Within quotes, as `foo': or 'foo':.
      then
         First := First + 1;
      end if;

      if Last >= First and then Line (Last) = ':'
      then
         Last := Last - 1;
      end if;

      if Last >= First and then Line (Last) = '''
      then
         Last := Last - 1;
      end if;

      return Line (First .. Last);
   end referring_Function;



   function plain_Class (Name : in String) return String
   --
   -- The Name of a class, as g++ tells it, less its key, as 'class ', or a 'const ', a leading
   -- '::' and the arguments of a template, else "" where what is left is not a name with scopes.
   --
   is
      Rest  : unbounded_String := to_unbounded_String (Name);
      Angle : Natural;


      procedure pass (Key : in String)
      is
      begin
         if Index (Rest, Key) = 1
         then
            Delete (Rest, 1, Key'Length);
         end if;
      end pass;

   begin
      pass ("const ");
      pass ("class ");
      pass ("struct ");
      pass ("union ");

      Angle := Index (Rest, "<");

      if Angle /= 0
      then
         Delete (Rest, Angle, Length (Rest));
      end if;

      if Index (Rest, "::") = 1
      then
         Delete (Rest, 1, 2);
      end if;

      if        Length (Rest) = 0
        or else (for some Each of to_String (Rest) => Each not in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | ':')
      then
         return "";
      end if;

      return to_String (Rest);
   end plain_Class;



   function incomplete_Type (Line : in String) return String
   is
      Marker  : constant String  := ": error: ";
      Error   : constant Natural := Index (Line, Marker);
      Message : constant String  := (if Error = 0 then "" else Line (Error + Marker'Length .. Line'Last));
      Opening : constant Natural := Index (Message, "'");
      Closing : constant Natural := (if Opening = 0 then 0 else Index (Message, "'", From => Opening + 1));
      Quoted  : constant String  := (if Closing = 0 then "" else Message (Opening + 1 .. Closing - 1));


      function begins (Prefix : in String) return Boolean
      is (Message'Length >= Prefix'Length and then Message (Message'First .. Message'First + Prefix'Length - 1) = Prefix);

   begin
      if Quoted = ""
      then
         return "";

      elsif    (begins ("return type '") and then Message (Closing .. Message'Last) = "' is incomplete")
        or else begins ("invalid use of incomplete type '")
      then
         return plain_Class (Quoted);

      elsif         begins ("invalid application of '")                     -- As of 'sizeof', where a template of the C++ library
           and then Index (Message, "' to incomplete type '") = Closing     -- destroys an object, as 'std::unique_ptr<T>' does.
      then
         declare
            Marker : constant String   := "' to incomplete type '";
            Start  : constant Positive := Closing + Marker'Length;
            Ending : constant Natural  := Index (Message, "'", From => Start);
         begin
            return (if Ending = 0 then "" else plain_Class (Message (Start .. Ending - 1)));
         end;

      elsif         begins ("aggregate '")
           and then Index (Message, "' has incomplete type") = Closing
      then
         declare
            Blank : constant Natural := Index (Quoted, " ", Going => ada.Strings.Backward);     -- Ahead of the name of the variable.
         begin
            return (if Blank = 0 then "" else plain_Class (Quoted (Quoted'First .. Blank - 1)));
         end;

      else
         return "";
      end if;
   end incomplete_Type;



   function declared_Class (Line : in String) return String
   is
      Marker : constant String  := "declaration of '";
      Found  : constant Natural := Index (Line, Marker);
      Ending : constant Natural := (if Found = 0 then 0 else Index (Line, "'", From => Found + Marker'Length));
   begin
      if        Ending = 0
        or else Index (Line, ": note: ") = 0
      then
         return "";
      end if;

      return plain_Class (Line (Found + Marker'Length .. Ending - 1));
   end declared_Class;



   function handle_Type (Line : in String) return String
   is
      Marker : constant String  := "swig4ada: ";
      Found  : constant Natural := Index (Line, Marker);
      Start  :          Positive;
      Ending :          Natural;
      Last   :          Natural;
   begin
      if        Found = 0
        or else Index (Line, "static assertion failed")                    = 0     -- gcc's, and clang's "... failed due to requirement '...': swig4ada: ".
        or else Index (Line, "show the tool the definition of the type.") = 0
      then
         return "";
      end if;

      Start := Found + Marker'Length;

      if         Start        <= Line'Last
        and then Line (Start)  = '\'     -- As gcc writes it in a wrapper of C.
      then
         Start := Start + 1;
      end if;

      if        Start         > Line'Last
        or else Line (Start) /= '''
      then
         return "";
      end if;

      Ending := Index (Line, "'", From => Start + 1);

      if Ending = 0
      then
         return "";
      end if;

      Last := Ending - 1;

      if Line (Last) = '\'
      then
         Last := Last - 1;
      end if;

      return plain_Class (Line (Start + 1 .. Last));
   end handle_Type;



   function handle_Use (Line : in String) return String
   is
      Marker : constant String  := " is read as an address in ";
      Found  : constant Natural := (if handle_Type (Line) = "" then 0 else Index (Line, Marker));
      Start  :          Positive;
      Ending :          Natural;
   begin
      if Found = 0
      then
         return "";     -- As of a pointer to a function, which is passed as an address.
      end if;

      Start := Found + Marker'Length;

      if         Start        <= Line'Last
        and then Line (Start)  = '\'     -- As gcc writes it in a wrapper of C.
      then
         Start := Start + 1;
      end if;

      if        Start         > Line'Last
        or else Line (Start) /= '''
      then
         return "";
      end if;

      Ending := Index (Line, "'", From => Start + 1);

      if Ending = 0
      then
         return "";
      end if;

      if Line (Ending - 1) = '\'
      then
         Ending := Ending - 1;
      end if;

      return Line (Start + 1 .. Ending - 1);
   end handle_Use;



   Defined_Marker : constant String := "' is defined in header '<";


   function standard_Header (Line : in String) return String
   is
      Note   : constant Natural := Index (Line, ": note: '");
      Found  : constant Natural := (if Note = 0 then 0 else Index (Line, Defined_Marker, From => Note));
      Ending : constant Natural := (if Found = 0 then 0 else Index (Line, ">'", From => Found + Defined_Marker'Length));
   begin
      if Ending <= Found + Defined_Marker'Length
      then
         return "";
      end if;

      return Line (Found + Defined_Marker'Length - 1 .. Ending);
   end standard_Header;



   function standard_Name (Line : in String) return String
   is
      Note  : constant String  := ": note: '";
      First : constant Natural := Index (Line, Note);
      Found : constant Natural := (if First = 0 then 0 else Index (Line, Defined_Marker, From => First));
   begin
      if        Found <= First + Note'Length
        or else standard_Header (Line) = ""
      then
         return "";
      end if;

      return Line (First + Note'Length .. Found - 1);
   end standard_Name;



   function missing_Header (Lines : in String) return String
   is
      Fatal   : constant String  := ": fatal error: ";
      Missing : constant String  := ": No such file or directory";
      First   : constant Natural := Index (Lines, Fatal);
   begin
      if First = 0
      then
         return "";
      end if;

      declare
         Name_First : constant Positive := First + Fatal'Length;
         Line_End   : constant Natural  := Index (Lines, [1 => LF], From => Name_First);
         Line       : constant String   := Lines (Name_First .. (if Line_End = 0 then Lines'Last else Line_End - 1));
         Ending     : constant Natural  := Index (Line, Missing, Going => ada.Strings.Backward);
      begin
         return (if Ending = 0 then "" else Line (Line'First .. Ending - 1));
      end;
   end missing_Header;



   function left_Body (Message : in String) return String
   is
      Error : constant String  := ": error: spec of this package does not allow a body";
      First : constant Natural := Index (Message, Error, Going => ada.Strings.Backward);
   begin
      if        First = 0
        or else First + Error'Length - 1 /= Message'Last
      then
         return "";
      end if;

      declare
         Last : Natural := First - 1;     -- Of the file, its line and its column.
      begin
         for Unused in 1 .. 2     -- Its column and its line.
         loop
            declare
               Colon : constant Natural := Index (Message (Message'First .. Last), ":", Going => ada.Strings.Backward);
            begin
               if        Colon = 0
                 or else Colon = Last
                 or else (for some Each of Message (Colon + 1 .. Last) => Each not in '0' .. '9')
               then
                  return "";
               end if;

               Last := Colon - 1;
            end;
         end loop;

         return (if         Last - Message'First + 1 > 4
                   and then Message (Last - 3 .. Last) = ".adb" then Message (Message'First .. Last)
                                                               else "");
      end;
   end left_Body;



   function is_of_Wrapper (Line : in String;   Before : in Natural) return Boolean
   --
   -- Whether the file of the Line, ahead of its line and column, which end Before, is of C or
   -- C++ rather than a header: the wrapper, which alone is compiled.
   --
   is
      Last : Natural := Before;
   begin
      for Each in 1 .. 2     -- Its column and its line.
      loop
         declare
            Colon : constant Natural := Index (Line (Line'First .. Last), ":", Going => ada.Strings.Backward);
         begin
            if        Colon = 0
              or else Colon = Last
              or else (for some Each of Line (Colon + 1 .. Last) => Each not in '0' .. '9')
            then
               return False;
            end if;

            Last := Colon - 1;
         end;
      end loop;

      return Extension (Line (Line'First .. Last)) in "c" | "cxx" | "cpp" | "cc" | "C" | "c++";
   end is_of_Wrapper;



   function expanded_Macro (Line : in String) return String
   is
      Marker : constant String  := ": note: in expansion of macro '";
      Note   : constant Natural := Index (Line, Marker);
      Quote  : constant Natural := (if Note = 0 then 0 else Index (Line, "'", From => Note + Marker'Length));
   begin
      if        Quote = 0
        or else not is_of_Wrapper (Line, Before => Note - 1)
      then
         return "";
      end if;

      return Line (Note + Marker'Length .. Quote - 1);
   end expanded_Macro;



   function undeclared_Name (Line : in String;   in_Header : in Boolean := False) return String
   is
      Marker  : constant String  := ": error: ";
      Error   : constant Natural := Index (Line, Marker);
      Message : constant String  := (if Error = 0 then "" else Line (Error + Marker'Length .. Line'Last));


      function Quoted (After : in Positive) return String
      --
      -- That of the first quotes from After in the Message, or "" where there are none.
      --
      is
         First : constant Natural := Index (Message, "'", From => After);
         Last  : constant Natural := (if First = 0 then 0 else Index (Message, "'", From => First + 1));
      begin
         return (if Last = 0 then "" else Message (First + 1 .. Last - 1));
      end Quoted;


      function Name return String
      is
         First : constant String  := Quoted (Message'First);
         Rest  : constant Natural := Message'First + First'Length + 2;     -- After its quotes.


         function has (Words : in String) return Boolean
         is (Index (Message, Words, From => Rest) = Rest);


         function Unqualified (Class : in String) return String
         is
         begin
            for Each of Filenames.Vector' (["struct ", "class ", "union "])
            loop
               if Index (Class, Each) = Class'First
               then
                  return Class (Class'First + Each'Length .. Class'Last);
               end if;
            end loop;

            return Class;
         end Unqualified;

      begin
         if Index (Message, "implicit declaration of function '") = Message'First     -- Of gcc,
         then
            return Quoted (Message'First);

         elsif First = "" or else Message (Message'First) /= '''
         then
            return "";

         elsif has (" undeclared")     -- as of a variable,
           or else has (" was not declared in this scope")     -- and of g++.
         then
            return First;

         elsif has (" is not a member of '")
         then
            return Quoted (Rest) & "::" & First;

         elsif     has (" has not been declared")
           and then Index (First, "::") = First'First
         then
            return First (First'First + 2 .. First'Last);

         elsif Index (Message, " has no member named '", From => Rest) /= 0     -- Of a class, which may be told by another name too: 'T' {aka 'struct S'},
         then
            declare
               Member : constant String := Quoted (Index (Message, " has no member named '", From => Rest) + 1);
               Other  : constant String := (if has (" {aka '") then Quoted (Rest) else "");
            begin
               if Index (First, "swig_ada_") = First'First     -- which it is where the first is the wrapper's own, as of a check of a layout.
               then
                  return (if Other = "" then "" else Unqualified (Other) & "::" & Member);
               end if;

               return Unqualified (First) & "::" & Member;
            end;
         end if;

         return "";
      end Name;

   begin
      if        Error = 0
        or else not (in_Header or else is_of_Wrapper (Line, Before => Error - 1))
      then
         return "";
      end if;

      declare
         Result : constant String := Name;
      begin
         return (if Index (Result, "std::") = Result'First then "" else Result);
      end;
   end undeclared_Name;



   function undeclared_Scope (Line : in String) return String
   is
      Marker : constant String  := ": error: '";
      Error  : constant Natural := Index (Line, Marker);
      Quote  : constant Natural := (if Error = 0 then 0 else Index (Line, "' has not been declared", From => Error + Marker'Length));
   begin
      if        Quote = 0
        or else Line (Error + Marker'Length) = ':'     -- As '::k'.
      then
         return "";
      end if;

      return undeclared_Name (  Line (Line'First .. Error + Marker'Length - 1)     -- Which takes it as '::S', of the wrapper and not of 'std'.
                              & "::"
                              & Line (Error + Marker'Length .. Line'Last));
   end undeclared_Scope;



   function unknown_Name (Line : in String) return String
   is
      Marker : constant String  := ": error: '";
      Error  : constant Natural := Index (Line, Marker);
      First  : constant Natural := (if Error = 0 then 0 else Error + Marker'Length);     -- Of the name,
      Quote  : constant Natural := (if Error = 0 then 0 else Index (Line, "'", From => First));     -- and the quote which ends it.


      function has (Words : in String) return Boolean     -- Whether the Words follow the quote of the name.
      is (Index (Line, Words, From => Quote + 1) = Quote + 1);


      function Scope_after (Words : in String) return String
      --
      -- That which is quoted after the Words, which follow the quote of the name, and end in
      -- the opening quote.
      --
      is
         Close : constant Natural := Index (Line, "'", From => Quote + Words'Length + 1);
      begin
         return (if Close = 0 then "" else Line (Quote + Words'Length + 1 .. Close - 1));
      end Scope_after;


      function Plain (Name : in String) return String     -- The Name, less a '::' ahead, where it is of an identifier and scopes.
      is
         Start : constant Positive := (if Index (Name, "::") = Name'First then Name'First + 2 else Name'First);
      begin
         if        Start > Name'Last
           or else (for some Each of Name (Start .. Name'Last) => Each not in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | ':')
         then
            return "";
         end if;

         return Name (Start .. Name'Last);
      end Plain;

   begin
      if        Quote = 0
        or else is_of_Wrapper (Line, Before => Error - 1)
      then
         return "";
      end if;

      declare
         Name   : constant String := Plain (Line (First .. Quote - 1));
         Result : constant String := (if    Name = ""                                 then ""
                                      elsif     has (" does not name a type")
                                        or else has (" has not been declared")
                                        or else has (" was not declared in this scope") then Name
                                      elsif     has (" in namespace '")
                                        and then Index (Line, "' does not name a", From => Quote + 1) /= 0
                                                                                      then Plain (Scope_after (" in namespace '")) & "::" & Name
                                      elsif has (" is not a member of '")             then Plain (Scope_after (" is not a member of '")) & "::" & Name
                                      else                                                 "");
      begin
         return (if        Result = ""
                   or else Index (Result, "::") = Result'First     -- Of a scope which is not plain.
                   or else Index (Result, "std::") = Result'First
                 then ""
                 else Result);
      end;
   end unknown_Name;



   function missing_Count (Errors : in String) return Natural
   is
      Symbols : Filenames.Vector;
      First   : Positive := Errors'First;
      Last    : Natural;
   begin
      while First <= Errors'Last
      loop
         Last := Index (Errors, [1 => LF], From => First);

         if Last = 0
         then
            Last := Errors'Last + 1;
         end if;

         declare
            Symbol : constant String := missing_Symbol (Errors (First .. Last - 1));
         begin
            if Symbol /= ""
            then
               Filenames.add (Symbol, To => Symbols);
            end if;
         end;

         First := Last + 1;
      end loop;

      return Natural (Symbols.Length);
   end missing_Count;



   function is_Error (Line : in String) return Boolean
   is
   begin
      return        error_Count (Line) > 0
             or else missing_Symbol (Line) /= ""
             or else Index (Line, ": cannot find ") /= 0;     -- A library, as 'ld: cannot find -lfoo: No such file or directory'.
   end is_Error;



   function check_Folder return String
   is
      use ada.Strings;

      Process : constant String := trim (GNAT.OS_Lib.pid_to_Integer (GNAT.OS_Lib.current_process_Id)'Image, Left);
   begin
      return ada.environment_Variables.Value ("TMPDIR", Default => "/tmp") & "/swig4ada_gui-" & Process;
   end check_Folder;



   function is_Below (Name : in String) return Boolean
   --
   -- Whether the Name is of a file below a folder ('upb/port/undef.inc'), so that its file in a
   -- folder is within that: not one which is absolute, nor goes up a folder.
   --
   is
      Parts : constant Filenames.Vector := Words_of (ada.Strings.fixed.Translate (Name, ada.Strings.maps.to_Mapping ("/", " ")));
   begin
      return         Name /= ""
             and then Name (Name'First) /= '/'
             and then not Parts.contains ("..")
             and then ada.Strings.fixed.Index (Name, " ") = 0;
   end is_Below;



   function made_Empty (Folder : in String;
                        Name   : in String) return Boolean
   --
   -- Whether an empty file of the Name, which must be below a folder (is_Below), is made in the
   -- Folder.
   --
   is
   begin
      if not is_Below (Name)
      then
         return False;
      end if;

      ada.Directories.create_Path (ada.Directories.containing_Directory (Folder & "/" & Name));
      text_File.save (Folder & "/" & Name, "");
      return True;

   exception
      when ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
         return False;
   end made_Empty;



   most_Missing : constant := 10;     -- The most headers which gcc does not find that asked_Macros makes empty files of, one at a time,
   most_Emptied : constant := 500;    -- and all at once.


   function asked_Macros (Switches : in Filenames.Vector;
                          Language : in String;
                          Input    : in String;
                          Emptied  : in String := "") return Header.Definition_Map
   --
   -- Those which gcc defines in the Language ('c', 'c++') with the Switches ('-std=c11'), after
   -- the Input, each to its definition, by its name, as gcc tells them ('-dM'), though it tells
   -- of an error ('#error'); none where it can not be run. Where it stops at an include which it
   -- does not find, and the Emptied names a folder, the header is made an empty file in it,
   -- which gcc is given ahead of the other folders ('-I'), and it is asked again, and so on, for
   -- at most most_Missing headers: TensorFlow's tsl/platform/fingerprint.h includes
   -- '<farmhash.h>'. Where it stops at a second, each which it does not find is made so at
   -- once (empty_All). Where it stops still, it tells of none, so it is asked again for each
   -- definition and each undefinition as it comes ('-dD'), and those which it has defined by
   -- then are taken.
   --
   is
      use GNAT.OS_Lib;

      Program :         GNAT.OS_Lib.String_Access := Locate_Exec_On_Path ("gcc");
      Given   :         Filenames.Vector          := Switches;     -- With the Emptied, once a header is made in it.
      Status  : aliased Integer                   := 1;
      Result  :         Header.Definition_Map;


      function Output (Dump : in String;   More : in String := "") return String
      --
      -- What gcc writes, asked by the Dump ('-dM', '-dD' or '-M'), with More ('-MG') where it is
      -- not "". What it tells of errors and warnings
      -- is read with it, in plain words ('LC_ALL=C'), as it may be more than a pipe holds:
      -- protobuf's port_def.inc, read again where its port_undef.inc is empty (included_Macros),
      -- tells of each of its macros. But for '-dD', which it is run for by a shell which leaves
      -- them out, as they would come within the lines of its output, which it writes by the
      -- block, as it comes to them.
      --
      is
         Quiet    : constant Boolean                   := Dump = "-dD";
         Launcher :          GNAT.OS_Lib.String_Access := Locate_Exec_On_Path (if Quiet then "sh" else "env");
         Words    :          Filenames.Vector          := (if Quiet then ["-c", "exec ""$0"" ""$@"" 2>/dev/null", Program.all]
                                                                    else ["LC_ALL=C", Program.all]);
         Text     :          unbounded_String;
      begin
         if Launcher = null
         then
            return "";
         end if;

         Words.append_Vector (Given);
         Words.append (Dump);

         if More /= ""
         then
            Words.append (More);
         end if;

         Words.append_Vector (["-E", "-x", Language, "-"]);

         declare
            Arguments : Argument_List (1 .. Natural (Words.Length));
         begin
            for Each in Arguments'Range
            loop
               Arguments (Each) := new String'(Words (Each));
            end loop;

            begin
               Text := to_unbounded_String (GNAT.Expect.Get_Command_Output (Launcher.all, Arguments,
                                                                            Input      => Input,
                                                                            Status     => Status'Access,
                                                                            Err_To_Out => True));     -- Else it is not read, and gcc stops once it fills a pipe.
            exception
               when GNAT.Expect.Invalid_Process =>
                  null;     -- So there are none.
            end;

            for Each of Arguments
            loop
               free (Each);
            end loop;
         end;

         free (Launcher);
         return to_String (Text);
      end Output;


      procedure empty_All
      --
      -- Makes in the Emptied an empty file of each header which gcc does not find, as it tells
      -- them all at once where it takes them for files which are to be made ('-M -MG'), by
      -- their names as the includes have them, of the rule of its input ('-: '), where it would
      -- else stop at each in turn: TensorFlow's copy of envoy's .upb.h include some dozens of
      -- .upb_minitable.h which it lacks, at 0.3 s a run.
      --
      is
         Told  : constant String  := Output ("-M", More => "-MG");
         Rule  : constant Natural := (if Told'Length >= 3 and then Told (Told'First .. Told'First + 2) = "-: " then Told'First
                                                                                                             else Index (Told, LF & "-: "));
         First :          Natural := (if Rule = 0 then Told'Last + 1 else Index (Told, ": ", From => Rule) + 2);
         Last  :          Natural;
         Made  :          Natural := 0;
      begin
         while First <= Told'Last
         loop
            if    Told (First) = LF     -- As one which goes on ends in a '\' ahead of it, which is passed over below.
            then
               exit;

            elsif Told (First) = ' '
            then
               First := First + 1;

            elsif         Told (First) = '\'
              and then First < Told'Last
              and then Told (First + 1) = LF
            then
               First := First + 2;

            else
               Last := First;

               while         Last < Told'Last
                 and then Told (Last + 1) not in ' ' | LF
               loop
                  Last := Last + 1;
               end loop;

               declare
                  Name : constant String := Told (First .. Last);
               begin
                  if         Name (Name'First) /= '/'     -- As one which gcc finds is named in full, from the folders which it is given.
                    and then not ada.Directories.exists (Name)
                    and then is_Below (Name)
                    and then not ada.Directories.exists (Emptied & "/" & Name)
                    and then made_Empty (Emptied, Name)
                  then
                     Made := Made + 1;
                  end if;

               exception
                  when ada.IO_Exceptions.Name_Error =>
                     null;     -- As it is no name of a file.
               end;

               exit when Made = most_Emptied;
               First := Last + 1;
            end if;
         end loop;
      end empty_All;


      procedure take (Lines : in String)
      --
      -- Into the Result, each definition of the Lines ('#define N 1'), in turn, and out of it, each
      -- undefinition ('#undef N'), as '-dD' tells them.
      --
      is
         Defining   : constant String := "#define ";
         Undefining : constant String := "#undef ";

         First : Positive := Lines'First;
         Last  : Natural;


         function Name_of (Definition : in String) return String
         --
         -- That which the Definition ('N(x) x', 'N') begins with.
         --
         is
            Name_Last : Natural := Definition'First - 1;
         begin
            while         Name_Last < Definition'Last
                 and then Definition (Name_Last + 1) not in ' ' | '('     -- As one of parameters has no blank ahead of them.
            loop
               Name_Last := Name_Last + 1;
            end loop;

            return Definition (Definition'First .. Name_Last);
         end Name_of;


         function begins (Line   : in String;
                          Marker : in String) return Boolean
         is
         begin
            return         Line'Length > Marker'Length
                   and then Line (Line'First .. Line'First + Marker'Length - 1) = Marker;
         end begins;


      begin
         while First <= Lines'Last
         loop
            Last := Index (Lines, [1 => LF], From => First);
            Last := (if Last = 0 then Lines'Last else Last - 1);

            declare
               Line : constant String := Lines (First .. Last);
            begin
               if begins (Line, Defining)
               then
                  declare
                     Definition : constant String := Line (Line'First + Defining'Length .. Line'Last);
                  begin
                     Result.include (Name_of (Definition), Definition);
                  end;

               elsif begins (Line, Undefining)
               then
                  Result.exclude (Name_of (Line (Line'First + Undefining'Length .. Line'Last)));
               end if;
            end;

            First := Last + 2;
         end loop;
      end take;


   begin
      if Program /= null
      then
         for Round in 0 .. most_Missing
         loop
            declare
               Told    : constant String := Output ("-dM");
               Missing : constant String := (if Emptied = "" or else Round = most_Missing then "" else missing_Header (Told));
            begin
               if         is_Below (Missing)
                 and then not ada.Directories.exists (Emptied & "/" & Missing)     -- Else gcc does not look for it there, as after an '#include_next'.
                 and then made_Empty (Emptied, Missing)
               then
                  if not Given.contains ("-I" & Emptied)
                  then
                     Given.prepend ("-I" & Emptied);
                  end if;

                  if Round = 1     -- As a second suggests more, and each run tells but one.
                  then
                     empty_All;
                  end if;

               else
                  take (Told);
                  exit;
               end if;
            end;
         end loop;

         if         Result.is_Empty
           and then Status /= 0
         then
            take (Output ("-dD"));     -- As it stopped.
         end if;

         free (Program);
      end if;

      return Result;
   end asked_Macros;



   the_Platform : Header.Definition_Map;     -- As gcc told them (platform_Macros),
   is_Asked     : Boolean := False;          -- once it has been asked.


   function is_of_Data (Name : in String) return Boolean
   --
   -- Whether the Name is that of a macro of gcc which tells of the data of the platform: the
   -- order of its bytes, the size of a type, or the largest or least of one.
   --
   is
      function begins (Part : in String) return Boolean
      is (Name'Length >= Part'Length and then Name (Name'First .. Name'First + Part'Length - 1) = Part);

      function ends (Part : in String) return Boolean
      is (Name'Length >= Part'Length and then Name (Name'Last - Part'Length + 1 .. Name'Last) = Part);

   begin
      return         begins ("__SIZEOF_")
             or else begins ("__ORDER_")
             or else ends   ("_MAX__")
             or else ends   ("_MIN__")
             or else ends   ("_WIDTH__")
             or else Name in "__BYTE_ORDER__" | "__FLOAT_WORD_ORDER__" | "__CHAR_BIT__" | "__CHAR_UNSIGNED__"
                           | "__LP64__"       | "_LP64"                | "__ILP32__"    | "_ILP32";
   end is_of_Data;



   function platform_Macros return Header.Definition_Map
   is
      function is_of_Platform (Name : in String) return Boolean
      is (        is_of_Data (Name)     -- Of its data,
          or else Name in "__linux__"      | "__linux"              | "__gnu_linux__" | "__unix__" | "__unix" | "__ELF__"     -- of its system,
                        | "__APPLE__"      | "__MACH__"             | "__FreeBSD__"   | "__NetBSD__" | "__OpenBSD__"
                        | "_WIN32"         | "_WIN64"               | "__CYGWIN__"    | "__ANDROID__"
                        | "__x86_64__"     | "__x86_64"             | "__amd64__"     | "__amd64"    | "__i386__" | "__i386"     -- and of its processor.
                        | "__aarch64__"    | "__arm__"              | "__powerpc__"   | "__powerpc64__" | "__s390x__" | "__riscv" | "__loongarch64");
   begin
      if not is_Asked
      then
         for Each in asked_Macros (Switches => Filenames.Vectors.empty_Vector, Language => "c", Input => "").iterate
         loop
            if is_of_Platform (Header.Definition_Maps.Key (Each))
            then
               the_Platform.include (Header.Definition_Maps.Key (Each), Header.Definition_Maps.Element (Each));
            end if;
         end loop;

         is_Asked := True;
      end if;

      return the_Platform;
   end platform_Macros;



   the_own_Names   : array (Boolean) of Header.Name_Set;                     -- As gcc told them, of C and of C++ (own_Names),
   the_own_Version : array (Boolean) of Natural := [others => 0];          -- and the version of the standard (own_Version),
   are_Own_Told    : array (Boolean) of Boolean := [others => False];      -- once it has been asked.


   procedure ask_Own (is_CPP : in Boolean)
   --
   -- Asks gcc of the own_Names and the own_Version of the language, once.
   --
   is
   begin
      if are_Own_Told (is_CPP)
      then
         return;
      end if;

      declare
         Macros  : constant Header.Definition_Map := asked_Macros (Switches => Filenames.Vectors.empty_Vector,
                                                                   Language => (if is_CPP then "c++" else "c"),
                                                                   Input    => "");
         Version : constant String                := (if is_CPP then "__cplusplus" else "__STDC_VERSION__");
      begin
         for Each in Macros.iterate
         loop
            the_own_Names (is_CPP).include (Header.Definition_Maps.Key (Each));
         end loop;

         if Macros.contains (Version)
         then
            declare
               Definition : constant String  := Macros (Version);
               Value      : constant String  := trim (Definition (Definition'First + Version'Length .. Definition'Last), ada.Strings.Both);     -- Less its name.
               Last       :          Natural := Value'First - 1;
            begin
               while         Last < Value'Last
                    and then Last - Value'First < 8
                    and then Value (Last + 1) in '0' .. '9'
               loop
                  Last := Last + 1;
               end loop;

               if Last >= Value'First
               then
                  the_own_Version (is_CPP) := Natural'Value (Value (Value'First .. Last));
               end if;
            end;
         end if;
      end;

      are_Own_Told (is_CPP) := True;
   end ask_Own;


   function own_Names (is_CPP : in Boolean) return Header.Name_Set
   is
   begin
      ask_Own (is_CPP);
      return the_own_Names (is_CPP);
   end own_Names;



   function own_Version (is_CPP : in Boolean) return Natural
   is
   begin
      ask_Own (is_CPP);
      return the_own_Version (is_CPP);
   end own_Version;



   the_library_Names : array (Boolean) of Header.Name_Set;                     -- As gcc told them, of C and of C++ (library_Names),
   is_Library_Told   : array (Boolean) of Boolean := [others => False];        -- once it has been asked.


   function Includes (Names : in String) return String
   --
   -- An include of each of the Names, between blanks.
   --
   is
      Result : unbounded_String;
      First  : Positive := Names'First;
      Last   : Natural;
   begin
      while First <= Names'Last
      loop
         Last := Index (Names, " ", From => First);
         Last := (if Last = 0 then Names'Last else Last - 1);
         append (Result, "#include <" & Names (First .. Last) & ">" & LF);
         First := Last + 2;
      end loop;

      return to_String (Result);
   end Includes;


   C_Headers   : constant String := "assert.h ctype.h errno.h fcntl.h float.h inttypes.h limits.h locale.h math.h pthread.h setjmp.h"     -- The usual headers of the C library,
                                  & " signal.h stdarg.h stdbool.h stddef.h stdint.h stdio.h stdlib.h string.h sys/stat.h sys/types.h"
                                  & " time.h unistd.h wchar.h";
   CPP_Headers : constant String := "algorithm atomic exception functional iosfwd iostream limits map memory mutex new sstream string"     -- and of the C++ library.
                                  & " thread type_traits utility vector";



   function library_Names (is_CPP : in Boolean) return Header.Name_Set
   is
   begin
      if not is_Library_Told (is_CPP)
      then
         for Each in asked_Macros (Switches => Filenames.Vectors.empty_Vector,
                                   Language => (if is_CPP then "c++" else "c"),
                                   Input    => Includes (C_Headers) & (if is_CPP then Includes (CPP_Headers) else "")).iterate
         loop
            the_library_Names (is_CPP).include (Header.Definition_Maps.Key (Each));
         end loop;

         is_Library_Told (is_CPP) := True;
      end if;

      return the_library_Names (is_CPP);
   end library_Names;



   function layout_Macros return Header.Definition_Map
   is
      Result : Header.Definition_Map;
   begin
      for Each in platform_Macros.iterate
      loop
         declare
            Name       : constant String := Header.Definition_Maps.Key     (Each);
            Definition : constant String := Header.Definition_Maps.Element (Each);
         begin
            if         is_of_Data (Name)
              and then Name not in "__SIZEOF_INT128__" | "__SIZEOF_FLOAT80__" | "__SIZEOF_FLOAT128__"     -- Of types which swig4ada does not parse.
              and then Index (Definition, ".") = 0                                                        -- Not of a floating type ('3.4e+38F32').
            then
               Result.insert (Name, Definition);
            end if;
         end;
      end loop;

      return Result;
   end layout_Macros;



   function platform_Definitions (Output : in String) return Header.Definition_Map
   is
      Marker : constant String := "@@ """;
      Result :          Header.Definition_Map;
      First  :          Positive := Output'First;
      Last   :          Natural;
   begin
      while First <= Output'Last
      loop
         Last := Index (Output, [1 => LF], From => First);
         Last := (if Last = 0 then Output'Last else Last - 1);

         declare
            Line   : constant String  := trim (Output (First .. Last), ada.Strings.maps.Null_Set, ada.Strings.maps.to_Set (" " & ASCII.CR));
            Ending : constant Natural := (if         Line'Length > Marker'Length
                                            and then Line (Line'First .. Line'First + Marker'Length - 1) = Marker
                                          then Index (Line, """ @", From => Line'First + Marker'Length)
                                          else 0);     -- Of the name, at its closing quote.
         begin
            if Ending > Line'First + Marker'Length
            then
               declare
                  Name      : constant String := Line (Line'First + Marker'Length .. Ending - 1);
                  Expansion : constant String := trim (Line (Ending + 3 .. Line'Last), ada.Strings.Both);
               begin
                  if Expansion /= Name
                  then
                     Result.include (Name, (if Expansion = "" then Name else Name & ' ' & Expansion));     -- As gcc gives one of no body ('-dM').
                  end if;
               end;
            end if;
         end;

         First := Last + 2;
      end loop;

      return Result;
   end platform_Definitions;



   -- What swig4ada told of each probe (swig_Macros), by its option, its language and its
   -- standard ('-compiler-macros c++ c++20'): the macros, and which swig4ada it was, of what
   -- time.
   --
   type swig_Answer is
      record
         Macros : Header.Definition_Map;
         Asked  : unbounded_String;
         Time   : GNAT.OS_Lib.OS_Time;
      end record;

   package Answer_Maps is new ada.Containers.indefinite_ordered_Maps (String, swig_Answer);

   swig_Answers : Answer_Maps.Map;


   located_Path    : unbounded_String;     -- The PATH by which swig_Program last looked for swig4ada,
   located_Program : unbounded_String;     -- and the program which it found there, "" where none,
   is_Located      : Boolean := False;     -- once it has looked.


   function swig_Program return String
   --
   -- The program of swig4ada on the PATH, else "": looked for again only where the PATH
   -- changes, as each look tries each folder of it, and swig_Macros and library_Macros are
   -- asked for each header which a draft reads as swig4ada sees it.
   --
   is
      Path : constant String := (if ada.environment_Variables.exists ("PATH") then ada.environment_Variables.Value ("PATH") else "");
   begin
      if        not is_Located
        or else Path /= located_Path
      then
         declare
            use type GNAT.OS_Lib.String_Access;

            Found : GNAT.OS_Lib.String_Access := GNAT.OS_Lib.Locate_Exec_On_Path ("swig4ada");
         begin
            located_Program := to_unbounded_String (if Found = null then "" else Found.all);
            GNAT.OS_Lib.free (Found);
         end;

         located_Path := to_unbounded_String (Path);
         is_Located   := True;
      end if;

      return to_String (located_Program);
   end swig_Program;



   function swig_Macros (of_Compiler : in Boolean;
                         in_CPP      : in Boolean;
                         Standard    : in String;
                         Exceptions  : in Boolean := False) return Header.Definition_Map
   --
   -- Those which swig4ada defines, each to its definition, given '-platform-macros', or
   -- '-compiler-macros', in a module of C or of C++, under the Standard ('c++20', which
   -- '-std=c++20' names, or none), of each which gcc, or g++, defines with <limits.h> and
   -- <stdint.h> included, under GNU's form of the Standard, or of swig4ada's own (C90 or
   -- C++98) where there is none, by what its preprocessor makes of
   -- the name; none where it stops, as at an option which it does not know. Not those of the
   -- language and its version ('__cplusplus', '__STDC_VERSION__'), which swig4ada defines of
   -- itself, as the options decide them. swig4ada defines some otherwise under each standard,
   -- as gcc does ('__cpp_if_constexpr' from C++17, '__cpp_concepts' from C++20), and they are
   -- asked of g++ under the same, as it defines no '__cpp_concepts' under its own, C++17.
   -- With Exceptions, of '-compiler-macros' in C++, it is given '-cpp-exceptions' too, as it
   -- then defines those of the headers of the C++ library which its wrapper then includes.
   --
   is

      use GNAT.OS_Lib;

      Program : constant String           := swig_Program;
      Option  : constant String           := (if of_Compiler then "-compiler-macros" else "-platform-macros");
      Thrown  : constant Boolean          := Exceptions and then of_Compiler and then in_CPP;
      Key     : constant String           := Option & (if in_CPP then " c++ " else " c ") & Standard & (if Thrown then " exceptions" else "");
   begin
      if Program = ""
      then
         return Header.Definition_Maps.empty_Map;
      end if;

      if        not swig_Answers.contains (Key)
        or else Program /= swig_Answers (Key).Asked
        or else File_Time_Stamp (Program) /= swig_Answers (Key).Time
      then
         declare
            Folder     : constant String           := check_Folder & "-platform";     -- Not the check_Folder itself, which a run of Compile may be using.
            Probe      : constant String           := Folder & "/probe.i";
            Text       :          unbounded_String := to_unbounded_String ("%module probe" & LF);
            Words      :          Filenames.Vector := ["-ada"];
            Switches   :          Filenames.Vector;
            Status     : aliased  Integer          := 1;
            Output     :          unbounded_String;
            the_Answer :          swig_Answer;
         begin
            if in_CPP
            then
               Words.append ("-c++");
            end if;

            Words.append (Option);

            if Thrown
            then
               Words.append ("-cpp-exceptions");
            end if;

            if Standard /= ""
            then
               Words   .append ("-std=" & Standard);
               Switches.append ("-std=gnu" & Standard (Standard'First + 1 .. Standard'Last));     -- As the compiler of the wrapper, 'gnu++20' of 'c++20'.
            else
               Switches.append (if in_CPP then "-std=gnu++98" else "-std=gnu90");                -- swig4ada's own, where gcc's are later.
            end if;

            Words.append ("-E");
            Words.append (Probe);

            for Each in asked_Macros (Switches => Switches,
                                      Language => (if in_CPP then "c++" else "c"),
                                      Input    => "#include <limits.h>" & LF & "#include <stdint.h>" & LF
                                                  & (if in_CPP and then of_Compiler then "#include <version>" & LF     -- Those of the C++ library which
                                                                                    else "")).iterate               -- swig4ada defines ahead of the interface.
            loop
               append (Text, "@@ """ & Header.Definition_Maps.Key (Each) & """ @ " & Header.Definition_Maps.Key (Each) & LF);
            end loop;

            declare
               Arguments : Argument_List (1 .. Natural (Words.Length));
            begin
               for Each in Arguments'Range
               loop
                  Arguments (Each) := new String'(Words (Each));
               end loop;

               begin
                  ada.Directories.create_Path (Folder);
                  text_File.save (Probe, to_String (Text));
                  Output := to_unbounded_String (GNAT.Expect.Get_Command_Output (Program, Arguments,
                                                                                 Input  => "",
                                                                                 Status => Status'Access));
               exception
                  when GNAT.Expect.Invalid_Process | ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
                     Status := 1;
               end;

               for Each of Arguments
               loop
                  free (Each);
               end loop;
            end;

            if ada.Directories.exists (Folder)
            then
               ada.Directories.delete_Tree (Folder);
            end if;

            the_Answer.Macros := (if Status = 0 then platform_Definitions (to_String (Output))
                                                else Header.Definition_Maps.empty_Map);

            the_Answer.Macros.exclude ("__cplusplus");          -- Which the options decide, as '-std=c++17' does,
            the_Answer.Macros.exclude ("__STDC_VERSION__");
            the_Answer.Macros.exclude ("__STDC__");             -- and which swig4ada defines of itself.
            the_Answer.Asked := to_unbounded_String (Program);
            the_Answer.Time  := File_Time_Stamp (Program);

            swig_Answers.include (Key, the_Answer);
         end;
      end if;

      return swig_Answers (Key).Macros;
   end swig_Macros;



   function swig_platform_Macros (is_CPP : in Boolean := False;   Standard : in String := "") return Header.Definition_Map
   is (swig_Macros (of_Compiler => False, in_CPP => is_CPP, Standard => Standard));



   function swig_compiler_Macros (is_CPP     : in Boolean;
                                  Standard   : in String  := "";
                                  Exceptions : in Boolean := False) return Header.Definition_Map
   is (swig_Macros (of_Compiler => True, in_CPP => is_CPP, Standard => Standard, Exceptions => Exceptions));



   filters_Asked : unbounded_String;          -- The swig4ada which class_Filters asked last,
   filters_Time  : GNAT.OS_Lib.OS_Time;      -- of what time,
   the_Filters   : Header.Name_Set;           -- what it answered,
   filters_Known : Boolean := False;         -- once it has asked.


   function class_Filters return Header.Name_Set
   is
      use GNAT.OS_Lib;

      Program : constant String := swig_Program;
   begin
      if Program = ""
      then
         return Header.Name_Sets.empty_Set;
      end if;

      if        not filters_Known
        or else Program                  /= filters_Asked
        or else File_Time_Stamp (Program) /= filters_Time
      then
         declare
            Folder : constant String           := check_Folder & "-filters";     -- Not the check_Folder itself, which a run of Compile may be using.
            Words  : constant Filenames.Vector := ["-ada", "-c++", "-outdir", Folder, "-o", Folder & "/probe_wrap.cxx", Folder & "/probe.i"];
            Status : aliased  Integer          := 1;
            Output :          unbounded_String;

            -- 'Odd' overrides a function of its second base which can not be handed on to a type
            -- of Ada (864), and 'Unmade' inherits a pure one (861 of its constructors).
            --
            Probe  : constant String :=   "struct First  { virtual ~First  () {}  virtual int a () const { return 1; } };"                  & LF
                                        & "struct Second { virtual ~Second () {}  virtual int many (int n, ...) const { return n; } };"    & LF
                                        & "struct Driven { virtual ~Driven () {}  virtual int more (int n, ...) const = 0; };"            & LF
                                        & "struct Odd    : First, Second { int many (int n, ...) const override { return n + 1; } };"    & LF
                                        & "struct Unmade : First, Driven {};"                                                              & LF;
            Module : constant String :=   "%module probe"                  & LF
                                        & "%warnfilter (864) Odd;"         & LF
                                        & "%warnfilter (861) Unmade;"      & LF
                                        & "%include """ & Folder & "/probe.h""" & LF;

            Arguments : Argument_List (1 .. Natural (Words.Length));
         begin
            for Each in Arguments'Range
            loop
               Arguments (Each) := new String'(Words (Each));
            end loop;

            begin
               ada.Directories.create_Path (Folder);
               text_File.save (Folder & "/probe.h", Probe);
               text_File.save (Folder & "/probe.i", Module);
               Output := to_unbounded_String (GNAT.Expect.Get_Command_Output (Program, Arguments,
                                                                              Input      => "",
                                                                              Status     => Status'Access,
                                                                              Err_To_Out => True));     -- Where it tells its warnings.
            exception
               when GNAT.Expect.Invalid_Process | ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
                  Status := 1;
            end;

            for Each of Arguments
            loop
               free (Each);
            end loop;

            if ada.Directories.exists (Folder)
            then
               ada.Directories.delete_Tree (Folder);
            end if;

            the_Filters.clear;

            if Status = 0
            then
               if Index (Output, "derived from class 'Odd'") = 0
               then
                  the_Filters.include ("864");
               end if;

               if Index (Output, "the constructors of class 'Unmade'") = 0
               then
                  the_Filters.include ("861");
               end if;
            end if;

            filters_Asked := to_unbounded_String (Program);
            filters_Time  := File_Time_Stamp (Program);
            filters_Known := True;
         end;
      end if;

      return the_Filters;
   end class_Filters;



   -- What swig4ada told of the headers of the compiler's C++ library (library_Macros), under a
   -- standard ('c++20'): each name asked, the headers of the library of them, each with its
   -- macros, the names of the macros of the library which it was asked of, and which swig4ada
   -- it was, of what time.
   --
   type library_Answer is
      record
         Asked   : Header.Name_Set;
         Headers : Header.Library_Map;
         Macros  : Header.Name_Set;
         Program : unbounded_String;
         Time    : GNAT.OS_Lib.OS_Time;
      end record;

   package library_Answer_Maps is new ada.Containers.indefinite_ordered_Maps (String, library_Answer);
   package found_File_Maps     is new ada.Containers.indefinite_hashed_Maps  (String, Boolean, ada.Strings.Hash, "=");

   library_Answers : library_Answer_Maps.Map;
   found_Files     : found_File_Maps.Map;     -- Whether a file of a folder of '-I', of the name of a header of the library, is there,
   library_Files   : found_File_Maps.Map;     -- and whether a name is of a file of the library's folders (of_Library).
   Library_Places  : Filenames.Vector;        -- Those folders,
   are_Places_Read : Boolean := False;        -- once they are found.


   function of_Library (Name : in String) return Boolean
   --
   -- Whether the Name is of a file of the folders of the compiler's C++ library, as swig4ada's
   -- table of its headers is of each such file (its 'make_library_macros.py'): of those in
   -- which g++ looks which hold one of the files by which swig4ada knows such a folder. Else
   -- swig4ada would be asked of each name of a header of the libraries, a run for each header
   -- which names another, as boost's do, which made drafting take 29% longer.
   --
   is
      use GNAT.OS_Lib;
   begin
      if not are_Places_Read
      then
         are_Places_Read := True;

         for Each of search_Folders (is_CPP => True)
         loop
            if        is_regular_File (Each & "/bits/stl_algobase.h")     -- Of its headers,
              or else is_regular_File (Each & "/bits/c++config.h")        -- of those of the target,
              or else is_regular_File (Each & "/backward_warning.h")      -- and of the older ones.
            then
               Library_Places.append (Each);
            end if;
         end loop;
      end if;

      if not library_Files.contains (Name)
      then
         library_Files.insert (Name, (for some Each of Library_Places => is_regular_File (Each & "/" & Name)));
      end if;

      return library_Files (Name);
   end of_Library;


   function own_Names (Name : in String) return Header.Name_Set
   --
   -- The names of the macros of the library's own ('_GLIBCXX_VECTOR') which the file of the
   -- header of the Name, as g++ finds it in the folders of the library, defines in its own text,
   -- by a line of a '#define' of it.
   --
   is
      Result : Header.Name_Set;
   begin
      for Folder of Library_Places
      loop
         if GNAT.OS_Lib.is_regular_File (Folder & "/" & Name)
         then
            declare
               Text  : constant String := text_File.load (Folder & "/" & Name);
               First :          Natural := Text'First;
               Last  :          Natural;
               Next  :          Natural;
            begin
               while First <= Text'Last
               loop
                  Last := Index (Text, [1 => LF], From => First);
                  Last := (if Last = 0 then Text'Last else Last - 1);
                  Next := Index_non_Blank (Text (First .. Last));

                  if         Next /= 0
                    and then Text (Next) = '#'
                  then
                     Next := Index_non_Blank (Text (Next + 1 .. Last));

                     if         Next /= 0
                       and then Next + 5 < Last
                       and then Text (Next .. Next + 5) = "define"
                     then
                        Next := Index_non_Blank (Text (Next + 6 .. Last));

                        if         Next /= 0
                          and then Next + 7 <= Last
                          and then Text (Next .. Next + 7) = "_GLIBCXX"
                        then
                           declare
                              Ending : Natural := Next + 7;
                           begin
                              while         Ending < Last
                                and then Text (Ending + 1) in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '_'
                              loop
                                 Ending := Ending + 1;
                              end loop;

                              Result.include (Text (Next .. Ending));
                           end;
                        end if;
                     end if;
                  end if;

                  First := Last + 2;
               end loop;
            end;

            exit;     -- As g++ takes the first which it finds.
         end if;
      end loop;

      return Result;
   end own_Names;


   function library_Macros (Names       : in Header.Name_Set;
                            CPP_Version : in Positive;
                            Folders     : in Header.Name_Set) return Header.Library_Map
   is
      use GNAT.OS_Lib;

      Standard  : constant String := (if    CPP_Version >= 202302 then "c++23"     -- As swig4ada takes the standard of '__cplusplus'.
                                      elsif CPP_Version >= 202002 then "c++20"
                                      elsif CPP_Version >= 201703 then "c++17"
                                      elsif CPP_Version >= 201402 then "c++14"
                                      elsif CPP_Version >= 201103 then "c++11"
                                      else                             "c++98");
      Program   : constant String := swig_Program;
      Separator : constant String := "@@@";     -- Of what each macro expands to, on the line of a header of the probe.
      Result    : Header.Library_Map;


      function is_Found (Name : in String) return Boolean
      --
      -- Whether one of the Folders has a file of the Name.
      --
      is
      begin
         for Folder of Folders
         loop
            declare
               Place : constant String := Folder & "/" & Name;
            begin
               if not found_Files.contains (Place)
               then
                  found_Files.insert (Place, is_regular_File (Place));
               end if;

               if found_Files (Place)
               then
                  return True;
               end if;
            end;
         end loop;

         return False;
      end is_Found;


      procedure take (Output : in String;   Into : in out library_Answer)
      --
      -- The headers of the library which the Output of the probe tells of: of each, a line '@@
      -- "chrono" @ 1', and a line of what each of the macros of the Into expands to, in their
      -- order, each after a Separator ('@@ "chrono" @@@ 201907L @@@ 1 @@@ _GLIBCXX_DEQUE @@@'),
      -- those whose expansion is not their name, and of one whose expansion is nothing its name
      -- alone, as gcc gives one of no body ('-dM').
      --
      is
         Marker : constant String := "@@ """;
         First  :          Positive := Output'First;
         Last   :          Natural;
      begin
         while First <= Output'Last
         loop
            Last := Index (Output, [1 => LF], From => First);
            Last := (if Last = 0 then Output'Last else Last - 1);

            declare
               Line    : constant String  := trim (Output (First .. Last), ada.Strings.maps.Null_Set, ada.Strings.maps.to_Set (" " & ASCII.CR));
               Closing : constant Natural := (if         Line'Length > Marker'Length
                                                and then Line (Line'First .. Line'First + Marker'Length - 1) = Marker
                                              then Index (Line, """", From => Line'First + Marker'Length)
                                              else 0);     -- Of the name of the header.
            begin
               if Closing > Line'First + Marker'Length
               then
                  declare
                     Name : constant String := Line (Line'First + Marker'Length .. Closing - 1);
                  begin
                     if Line (Closing + 1 .. Line'Last) = " @ 1"     -- As swig4ada takes it for a header of the library.
                     then
                        Into.Headers.include (Name, Header.Definition_Maps.empty_Map);

                     elsif      Into.Headers.contains (Name)
                       and then Index (Line, Separator, From => Closing + 1) /= 0
                       and then trim (Line (Closing + 1 .. Index (Line, Separator, From => Closing + 1) - 1), ada.Strings.Both) = ""
                     then
                        declare
                           Macro : Header.Name_Sets.Cursor := Into.Macros.First;
                           From  : Positive                := Index (Line, Separator, From => Closing + 1) + Separator'Length;
                           Upto  : Natural;
                        begin
                           while Header.Name_Sets.has_Element (Macro)
                           loop
                              Upto := Index (Line, Separator, From => From);
                              exit when Upto = 0;

                              declare
                                 the_Macro : constant String := Header.Name_Sets.Element (Macro);
                                 Expansion : constant String := trim (Line (From .. Upto - 1), ada.Strings.Both);
                              begin
                                 if Expansion /= the_Macro
                                 then
                                    Into.Headers (Name).include (the_Macro, (if Expansion = "" then the_Macro else the_Macro & ' ' & Expansion));
                                 end if;
                              end;

                              From := Upto + Separator'Length;
                              Header.Name_Sets.next (Macro);
                           end loop;
                        end;
                     end if;
                  end;
               end if;
            end;

            First := Last + 2;
         end loop;
      end take;

      -- The headers of the C++ library which the standard names, which are asked at once, the
      -- first time, as most headers which include one of the library include some of them.
      --
      Usual : constant String := "algorithm any array atomic barrier bit bitset charconv chrono codecvt compare complex concepts "
                               & "condition_variable coroutine deque exception execution expected filesystem format forward_list "
                               & "fstream functional future initializer_list iomanip ios iosfwd iostream istream iterator latch limits "
                               & "list locale map memory memory_resource mutex new numbers numeric optional ostream print queue random "
                               & "ranges ratio regex scoped_allocator semaphore set shared_mutex source_location span spanstream "
                               & "sstream stack stacktrace stdexcept stop_token streambuf string string_view syncstream system_error "
                               & "thread tuple type_traits typeindex typeinfo unordered_map unordered_set utility valarray variant "
                               & "vector version cassert cctype cerrno cfenv cfloat cinttypes climits clocale cmath csetjmp csignal "
                               & "cstdarg cstddef cstdint cstdio cstdlib cstring ctime cuchar cwchar cwctype ";

   begin
      if Program = ""
      then
         return Result;
      end if;

      if        not library_Answers.contains (Standard)
        or else Program /= library_Answers (Standard).Program
        or else File_Time_Stamp (Program) /= library_Answers (Standard).Time
      then
         declare
            Fresh : library_Answer;
         begin
            for Each in asked_Macros (Switches => ["-std=" & Standard],
                                      Language => "c++",
                                      Input    => "#include <version>" & LF).iterate
            loop
               if Head (Header.Definition_Maps.Key (Each), 10) = "__cpp_lib_"
               then
                  Fresh.Macros.include (Header.Definition_Maps.Key (Each));
               end if;
            end loop;

            Fresh.Program := to_unbounded_String (Program);
            Fresh.Time    := File_Time_Stamp (Program);

            library_Answers.include (Standard, Fresh);
         end;
      end if;

      declare
         the_Answer : library_Answer renames library_Answers (Standard);
         Missing    :          Header.Name_Set;
      begin
         for Name of Names
         loop
            if         not the_Answer.Asked.contains (Name)
              and then of_Library (Name)
            then
               Missing.include (Name);
            end if;
         end loop;

         if         not Missing.is_Empty
           and then the_Answer.Asked.is_Empty
         then
            declare
               First : Positive := Usual'First;
               Last  : Natural;
            begin
               while First < Usual'Last
               loop
                  Last := Index (Usual, " ", From => First);

                  if of_Library (Usual (First .. Last - 1))
                  then
                     Missing.include (Usual (First .. Last - 1));
                  end if;

                  First := Last + 1;
               end loop;
            end;
         end if;

         if not Missing.is_Empty
         then
            declare
               Folder : constant String           := check_Folder & "-library";     -- Not the check_Folder itself, which a run of Compile may be using.
               Probe  : constant String           := Folder & "/probe.i";
               Text   :          unbounded_String := to_unbounded_String ("%module probe" & LF);
               Status : aliased  Integer          := 1;
               Output :          unbounded_String;
            begin
               -- The macros which it is asked of are those by which the library tells what it has
               -- ('__cpp_lib_chrono'), which g++ defines with <version> included, each of them, as
               -- the Answer is made (above), and, where swig4ada defines the library's own
               -- ('__GLIBCXX__', since 47c0f533), those which the headers asked define in their own
               -- text, but those which it defines from the start (Start): the guard of each
               -- ('_GLIBCXX_CMATH'), which a header may test, as wxWidgets' math.h does. Those which
               -- it so defines are in every reading where it defines the library's macros, as the
               -- options give them, and to ask of them at each header made the probe five times as
               -- long. To ask g++ for all which the headers define, with what they include, took
               -- 0.25 s, 20 times as long as <version> alone, for 81 more, the guards of its own bits
               -- ('_GLIBCXX_ATOMIC_BASE_H') and its helpers ('_GLIBCXX_ALWAYS_INLINE'), none of
               -- which a header of /usr/include outside the library tests: of the 34 of its own
               -- which they test, 20 are defined from the start, 9 nowhere, and 5 at a header, each
               -- the guard of a header which a program includes (<vector>, <deque>, <list>,
               -- <functional>, <cmath>), which its own text defines.
               --
               declare
                  Start : constant Header.Definition_Map := swig_compiler_Macros (is_CPP   => True,     -- As the options have it, which name no '-std' of
                                                                                  Standard => (if CPP_Version < 201103 then "" else Standard));     -- C++98, swig4ada's own.
               begin
                  if Start.contains ("__GLIBCXX__")
                  then
                     for Name of Missing
                     loop
                        for Macro of own_Names (Name)
                        loop
                           if not Start.contains (Macro)
                           then
                              the_Answer.Macros.include (Macro);
                           end if;
                        end loop;
                     end loop;
                  end if;
               end;

               for Name of Missing
               loop
                  for Macro of the_Answer.Macros     -- As swig4ada leaves one which is defined already, as by a header asked ahead.
                  loop
                     append (Text, "#undef " & Macro & LF);
                  end loop;

                  append (Text, "#include <" & Name & ">" & LF
                              & "#if __has_include (<" & Name & ">)" & LF     -- Of a header of the library, which swig4ada takes for one which is there.
                              & "#define swig4ada_GUI_library 1" & LF
                              & "#else" & LF
                              & "#define swig4ada_GUI_library 0" & LF
                              & "#endif" & LF
                              & "@@ """ & Name & """ @ swig4ada_GUI_library" & LF
                              & "#undef swig4ada_GUI_library" & LF
                              & "@@ """ & Name & """ " & Separator);

                  for Macro of the_Answer.Macros     -- On one line, as a line of each made the probe half as long again.
                  loop
                     append (Text, ' ' & Macro & ' ' & Separator);
                  end loop;

                  append (Text, LF);
               end loop;

               declare
                  Arguments : Argument_List := [new String'("-ada"),
                                                new String'("-c++"),
                                                new String'("-compiler-macros"),
                                                new String'("-std=" & Standard),
                                                new String'("-E"),
                                                new String'(Probe)];
               begin
                  begin
                     ada.Directories.create_Path (Folder);
                     text_File.save (Probe, to_String (Text));
                     Output := to_unbounded_String (GNAT.Expect.Get_Command_Output (Program, Arguments,
                                                                                    Input  => "",
                                                                                    Status => Status'Access));
                  exception
                     when GNAT.Expect.Invalid_Process | ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
                        Status := 1;
                  end;

                  for Each of Arguments
                  loop
                     free (Each);
                  end loop;
               end;

               if ada.Directories.exists (Folder)
               then
                  ada.Directories.delete_Tree (Folder);
               end if;

               if Status = 0
               then
                  take (to_String (Output), Into => the_Answer);
               end if;

               the_Answer.Asked.union (Missing);
            end;
         end if;

         for Name of Names
         loop
            if the_Answer.Headers.contains (Name)
            then
               Result.insert (Name, (if is_Found (Name) then Header.Definition_Maps.empty_Map     -- As swig4ada then finds that file.
                                                         else the_Answer.Headers (Name)));
            end if;
         end loop;
      end;

      return Result;
   end library_Macros;



   -- What swig4ada answered of the questions by the operators of headers (query_Answers), in a
   -- language under a standard ('c++ 202002'): the questions asked, its answers, and which
   -- swig4ada it was, of what time.
   --
   type query_Answer is
      record
         Asked   : Header.Name_Set;
         Answers : Header.Answer_Map;
         Program : unbounded_String;
         Time    : GNAT.OS_Lib.OS_Time;
      end record;

   package query_Answer_Maps is new ada.Containers.indefinite_ordered_Maps (String, query_Answer);

   query_Answers_of : query_Answer_Maps.Map;


   function query_Answers (Questions : in Header.Name_Set;
                           is_CPP    : in Boolean;
                           Version   : in Natural) return Header.Answer_Map
   is
      use GNAT.OS_Lib;

      Standard : constant String := (if is_CPP then (if    Version >= 202302 then "c++23"     -- As swig4ada takes the standard of '__cplusplus',
                                                     elsif Version >= 202002 then "c++20"
                                                     elsif Version >= 201703 then "c++17"
                                                     elsif Version >= 201402 then "c++14"
                                                     elsif Version >= 201103 then "c++11"
                                                     else                         "")
                                                else (if    Version >= 202311 then "c23"     -- or of '__STDC_VERSION__'.
                                                      elsif Version >= 201710 then "c17"
                                                      elsif Version >= 201112 then "c11"
                                                      elsif Version >= 199901 then "c99"
                                                      elsif Version >= 199409 then "c95"
                                                      else                         ""));
      Key      : constant String := (if is_CPP then "c++ " else "c ") & Standard;
      Program  : constant String := swig_Program;
      Result   : Header.Answer_Map;


      procedure take (Output : in String;   Asked : in Filenames.Vector;   Into : in out query_Answer)
      --
      -- The answers which the Output of the probe tells, of the Asked by their numbers: of each,
      -- a line '@@ 7 (', a line of each digit of its answer, the first first, and a line '@@ 7 )';
      -- a line '?' of one which is beyond them. None of one whose lines have a directive, as of a
      -- program which but writes the probe out again, where the preprocessor leaves none.
      --
      is
         First   : Positive := Output'First;
         Last    : Natural;
         Number  : Natural  := 0;          -- That of the question whose answer is being read, else 0.
         Answer  : Long_Long_Integer := 0;
         is_Good : Boolean  := False;
         Found   : Header.Answer_Map;
      begin
         while First <= Output'Last
         loop
            Last := Index (Output, [1 => LF], From => First);
            Last := (if Last = 0 then Output'Last else Last - 1);

            declare
               Line : constant String := trim (Output (First .. Last), ada.Strings.Both);
            begin
               if         Number /= 0
                 and then Line'Length > 0
                 and then Line (Line'First) = '#'
               then
                  is_Good := False;

               elsif     Line'Length > 5
                 and then Line (Line'First .. Line'First + 2) = "@@ "
                 and then Line (Line'Last) = '('
               then
                  Number  := Natural'Value (Line (Line'First + 3 .. Line'Last - 1));
                  Answer  := 0;
                  is_Good := True;

               elsif     Line'Length > 5
                 and then Line (Line'First .. Line'First + 2) = "@@ "
                 and then Line (Line'Last) = ')'
                 and then Number /= 0
               then
                  if         is_Good
                    and then Natural'Value (Line (Line'First + 3 .. Line'Last - 1)) = Number
                    and then Number <= Asked.last_Index
                  then
                     Found.include (Asked (Number), Answer);
                  end if;

                  Number := 0;

               elsif     Number /= 0
                 and then Line'Length = 1
                 and then Line (Line'First) in '0' .. '9'
               then
                  Answer := Answer * 10 + Long_Long_Integer (Character'Pos (Line (Line'First)) - Character'Pos ('0'));

               elsif     Number /= 0
                 and then Line = "?"
               then
                  is_Good := False;
               end if;
            exception
               when Constraint_Error =>     -- Of a marker which is not one.
                  Number := 0;
            end;

            First := Last + 2;
         end loop;

         for Each in Found.iterate
         loop
            Into.Answers.include (Header.Answer_Maps.Key (Each), Header.Answer_Maps.Element (Each));
         end loop;
      end take;

   begin
      if Program = ""
      then
         return Result;
      end if;

      if        not query_Answers_of.contains (Key)
        or else Program /= query_Answers_of (Key).Program
        or else File_Time_Stamp (Program) /= query_Answers_of (Key).Time
      then
         query_Answers_of.include (Key, (Program => to_unbounded_String (Program),
                                         Time    => File_Time_Stamp (Program),
                                         others  => <>));
      end if;

      declare
         the_Answer : query_Answer renames query_Answers_of (Key);
         Missing    : Filenames.Vector;
      begin
         for Each of Questions
         loop
            if not the_Answer.Asked.contains (Each)
            then
               Missing.append (Each);
            end if;
         end loop;

         if not Missing.is_Empty
         then
            declare
               Folder : constant String           := check_Folder & "-queries";     -- Not the check_Folder itself, which a run of Compile may be using.
               Probe  : constant String           := Folder & "/probe.i";
               Text   :          unbounded_String := to_unbounded_String ("%module probe" & LF);
               Status : aliased  Integer          := 1;
               Output :          unbounded_String;
               Words  :          Filenames.Vector := ["-ada"];
            begin
               for Each in Missing.first_Index .. Missing.last_Index
               loop
                  declare
                     Number   : constant String := trim (Positive'Image (Each), ada.Strings.Left);
                     Question : constant String := "(" & Missing (Each) & ")";
                  begin
                     append (Text, "@@ " & Number & " (" & LF
                                 & "#if " & Question & " < 0 || " & Question & " > 999999" & LF
                                 & "?" & LF
                                 & "#elif " & Question & " == 0" & LF
                                 & "0" & LF
                                 & "#elif " & Question & " == 1" & LF
                                 & "1" & LF
                                 & "#else" & LF);

                     for Place in reverse 0 .. 5     -- Each digit, of six, the first first.
                     loop
                        declare
                           Digit : constant String := "((" & Question & " /" & Natural'Image (10 ** Place) & ") % 10)";
                        begin
                           for Value in 1 .. 9
                           loop
                              append (Text, (if Value = 1 then "#if " else "#elif ") & Digit & " ==" & Natural'Image (Value) & LF
                                          & Character'Val (Character'Pos ('0') + Value) & LF);
                           end loop;

                           append (Text, "#else" & LF
                                       & "0" & LF
                                       & "#endif" & LF);
                        end;
                     end loop;

                     append (Text, "#endif" & LF
                                 & "@@ " & Number & " )" & LF);
                  end;
               end loop;

               if is_CPP
               then
                  Words.append ("-c++");
               end if;

               Words.append ("-compiler-macros");     -- As it defines gcc's own operators where '__GNUC__' is.

               if Standard /= ""
               then
                  Words.append ("-std=" & Standard);
               end if;

               Words.append ("-E");
               Words.append (Probe);

               declare
                  Arguments : Argument_List (1 .. Natural (Words.Length));
               begin
                  for Each in Arguments'Range
                  loop
                     Arguments (Each) := new String'(Words (Each));
                  end loop;

                  begin
                     ada.Directories.create_Path (Folder);
                     text_File.save (Probe, to_String (Text));
                     Output := to_unbounded_String (GNAT.Expect.Get_Command_Output (Program, Arguments,
                                                                                    Input      => "",
                                                                                    Status     => Status'Access,
                                                                                    Err_To_Out => True));     -- As it warns of each question which is not of the form that its operator takes.
                  exception
                     when GNAT.Expect.Invalid_Process | ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
                        Status := 1;
                  end;

                  for Each of Arguments
                  loop
                     free (Each);
                  end loop;
               end;

               if ada.Directories.exists (Folder)
               then
                  ada.Directories.delete_Tree (Folder);
               end if;

               if Status = 0
               then
                  take (to_String (Output), Asked => Missing, Into => the_Answer);
               end if;

               for Each of Missing
               loop
                  the_Answer.Asked.include (Each);
               end loop;
            end;
         end if;

         for Each of Questions
         loop
            if the_Answer.Answers.contains (Each)
            then
               Result.include (Each, the_Answer.Answers (Each));
            end if;
         end loop;
      end;

      return Result;
   end query_Answers;



   gcc_Version      : Header.Definition_Map;     -- The macros of the version of gcc, as it told them (compiler_Options),
   is_Version_Asked : Boolean := False;          -- once it has been asked.


   function compiler_Options (is_CPP : in Boolean) return String
   is
      Swig   : constant Header.Definition_Map := swig_compiler_Macros (is_CPP);
      Result :          unbounded_String      := to_unbounded_String ("-compiler-macros");


      procedure add (Name : in String)
      is
      begin
         if gcc_Version.contains (Name)
         then
            declare
               Definition : constant String := gcc_Version (Name);     -- 'NAME VALUE'.
            begin
               if Definition /= (if Swig.contains (Name) then Swig (Name) else "")
               then
                  append (Result, " -D" & Name & "=" & Definition (Definition'First + Name'Length + 1 .. Definition'Last));
               end if;
            end;
         end if;
      end add;

   begin
      if Swig.is_Empty
      then
         return "";
      end if;

      if not is_Version_Asked
      then
         for Each in asked_Macros (Switches => Filenames.Vectors.empty_Vector, Language => "c", Input => "").iterate
         loop
            if Header.Definition_Maps.Key (Each) in "__GNUC__" | "__GNUC_MINOR__" | "__GNUC_PATCHLEVEL__"
            then
               gcc_Version.include (Header.Definition_Maps.Key (Each), Header.Definition_Maps.Element (Each));
            end if;
         end loop;

         is_Version_Asked := True;
      end if;

      add ("__GNUC__");
      add ("__GNUC_MINOR__");
      add ("__GNUC_PATCHLEVEL__");

      return to_String (Result);
   end compiler_Options;



   the_Folders      : array (Boolean) of Filenames.Vector;     -- As gcc told them, of C and of C++ (search_Folders),
   are_Folders_Told : array (Boolean) of Boolean := [others => False];


   function search_Folders (is_CPP : in Boolean) return Filenames.Vector
   is
      use GNAT.OS_Lib;

      Start   : constant String                    := "#include <...> search starts here:";
      Finish  : constant String                    := "End of search list.";
      Program :          GNAT.OS_Lib.String_Access := Locate_Exec_On_Path ("gcc");
      Status  : aliased  Integer                   := 1;
      Output  :          unbounded_String;
      List    :          Argument_List             := [new String'("-E"), new String'("-v"), new String'("-x"), new String'(if is_CPP then "c++" else "c"),
                                                       new String'("-")];
   begin
      if not are_Folders_Told (is_CPP)
      then
         if Program /= null
         then
            begin
               Output := to_unbounded_String (GNAT.Expect.Get_Command_Output (Program.all, List,
                                                                              Input      => "",
                                                                              Status     => Status'Access,
                                                                              Err_To_Out => True));     -- Where it tells them.
            exception
               when GNAT.Expect.Invalid_Process =>
                  null;     -- So there are none.
            end;
         end if;

         declare
            Lines   : constant String := to_String (Output);
            First   : Positive        := Lines'First;
            Last    : Natural;
            is_Told : Boolean         := False;     -- Whether the lines are those of the folders.
         begin
            while First <= Lines'Last
            loop
               Last := Index (Lines, [1 => LF], From => First);
               Last := (if Last = 0 then Lines'Last else Last - 1);

               declare
                  Line : constant String := trim (Lines (First .. Last), ada.Strings.Both);
               begin
                  if    Line = Start  then   is_Told := True;
                  elsif Line = Finish then   is_Told := False;
                  elsif is_Told       then   Filenames.add (Filenames.absolute (Line), To => the_Folders (is_CPP));
                  end if;
               end;

               First := Last + 2;
            end loop;
         end;

         are_Folders_Told (is_CPP) := True;
      end if;

      free (Program);

      for Each of List
      loop
         free (Each);
      end loop;

      return the_Folders (is_CPP);
   end search_Folders;



   the_Library_Folders : Filenames.Vector;     -- As gcc told them (library_File),
   library_Path        : unbounded_String;     -- with the LIBRARY_PATH which they were told with,
   are_Libraries_Told  : Boolean := False;     -- once they have been.


   function library_Folders return Filenames.Vector
   is
      use GNAT.OS_Lib;

      Path : constant String := (if ada.environment_Variables.exists ("LIBRARY_PATH") then ada.environment_Variables.Value ("LIBRARY_PATH")
                                                                                       else "");
   begin
      if        not are_Libraries_Told
        or else library_Path /= Path
      then
         the_Library_Folders.clear;

         declare
            Start   : constant String                    := "libraries: =";
            Program :          GNAT.OS_Lib.String_Access := Locate_Exec_On_Path ("gcc");
            Status  : aliased  Integer                   := 1;
            Output  :          unbounded_String;
            List    :          Argument_List             := [1 => new String'("-print-search-dirs")];
         begin
            if Program /= null
            then
               begin
                  Output := to_unbounded_String (GNAT.Expect.Get_Command_Output (Program.all, List,
                                                                                 Input  => "",
                                                                                 Status => Status'Access));
               exception
                  when GNAT.Expect.Invalid_Process =>
                     null;     -- So there are none.
               end;
            end if;

            free (Program);
            free (List (1));

            declare
               Lines : constant String  := to_String (Output);
               First : constant Natural := Index (Lines, LF & Start);
               Last  :          Natural;
               Each  :          Positive;
            begin
               if First /= 0
               then
                  Last := Index (Lines, [1 => LF], From => First + 1);
                  Last := (if Last = 0 then Lines'Last else Last - 1);
                  Each := First + 1 + Start'Length;

                  while Each <= Last
                  loop
                     declare
                        Colon : constant Natural := Index (Lines (Each .. Last), ":");
                        Stop  : constant Natural := (if Colon = 0 then Last else Colon - 1);
                     begin
                        if Stop > Each     -- Less the '/' which gcc puts at the end.
                        then
                           Filenames.add (Lines (Each .. (if Lines (Stop) = '/' then Stop - 1 else Stop)), To => the_Library_Folders);
                        end if;

                        Each := Stop + 2;
                     end;
                  end loop;
               end if;
            end;
         end;

         library_Path       := to_unbounded_String (Path);
         are_Libraries_Told := True;
      end if;

      return the_Library_Folders;
   end library_Folders;



   function library_File (Name : in String;   Folders : in Filenames.Vector) return String
   is
      gcc_Folders : constant Filenames.Vector := library_Folders;     -- Named, as a loop over a function's result loses its elements.
   begin
      for Each of Folders
      loop
         if Filenames.is_Readable (Each & "/lib" & Name & ".so")
         then
            return Each & "/lib" & Name & ".so";
         end if;
      end loop;

      for Each of gcc_Folders
      loop
         if Filenames.is_Readable (Each & "/lib" & Name & ".so")
         then
            return Each & "/lib" & Name & ".so";
         end if;
      end loop;

      return "";
   end library_File;



   the_Limits       : Header.Name_Set;     -- As gcc told them (limit_Names),
   are_Limits_Asked : Boolean := False;    -- once it has been asked.


   function limit_Names return Header.Name_Set
   is
   begin
      if not are_Limits_Asked
      then
         for Each in asked_Macros (Switches => ["-std=c11", "-D_POSIX_C_SOURCE=200809L"],     -- So that those of POSIX are defined, as 'PATH_MAX', but not GNU's.
                                   Language => "c",
                                   Input    => "#include <stdint.h>" & LF & "#include <limits.h>" & LF & "#include <unistd.h>" & LF).iterate
         loop
            declare
               Name : constant String := Header.Definition_Maps.Key (Each);
            begin
               if        Name (Name'First) /= '_'     -- Not one of gcc's own, nor of the library's, as '__INT64_C',
                 or else (         (Head (Name, 6) = "_POSIX" or else Head (Name, 6) = "_XOPEN")     -- but those of the options of POSIX, as '_POSIX_THREADS',
                          and then Tail (Name, 7) /= "_SOURCE")                                       -- not of its features, as '_POSIX_C_SOURCE'.
               then
                  the_Limits.include (Name);
               end if;
            end;
         end loop;

         declare
            Floating : constant Header.Definition_Map := asked_Macros (Switches => ["-std=c11"],
                                                                       Language => "c",
                                                                       Input    => "#include <float.h>" & LF);

            function is_Whole (Name : in String;   Depth : in Natural := 0) return Boolean
            --
            -- Whether the macro of the Name is a whole number ('2', '(-125)'), or names one which is.
            --
            is
               Definition : constant String := (if Floating.contains (Name) then Floating (Name) else "");
               Value      : constant String := (if Definition'Length > Name'Length     -- Less its name.
                                                then trim (Definition (Definition'First + Name'Length .. Definition'Last), ada.Strings.Both)
                                                else "");
               Number     : constant String := trim (Value, ada.Strings.maps.to_Set ("(-"), ada.Strings.maps.to_Set (")"));
            begin
               if         Number /= ""
                 and then (for all Each of Number => Each in '0' .. '9')
               then
                  return True;

               elsif         Value /= ""
                     and then Depth < 3
                     and then (for all Each of Value => Each in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '_')
               then
                  return is_Whole (Value, Depth + 1);
               end if;

               return False;
            end is_Whole;

         begin
            for Each in Floating.iterate
            loop
               declare
                  Name : constant String := Header.Definition_Maps.Key (Each);
               begin
                  if         Name (Name'First) /= '_'
                    and then is_Whole (Name)
                  then
                     the_Limits.include (Name);
                  end if;
               end;
            end loop;
         end;

         are_Limits_Asked := True;
      end if;

      return the_Limits;
   end limit_Names;



   function included_Macros (Includes : in Filenames.Vector;
                             is_CPP   : in Boolean;
                             Options  : in String;
                             as_GNU   : in Boolean          := True;
                             Undoing  : in Filenames.Vector := []) return Header.Definition_Map
   is
      Switches : Filenames.Vector;
      Input    : unbounded_String;
      Emptied  : constant String := check_Folder & "-emptied";     -- Where each of the Undoing, and each header which gcc does not find
      is_Made  :          Boolean := False;                        -- (asked_Macros), is an empty file, which gcc finds ahead of the other,
                                                                   -- as the headers name it from a folder of the options or of its own
                                                                   -- ('upb/port/undef.inc'); not the check_Folder, which a run of Compile
                                                                   -- may be using.
   begin
      if Includes.is_Empty
      then
         return Header.Definition_Maps.empty_Map;
      end if;

      for Each of Undoing
      loop
         if made_Empty (Emptied, Each)     -- Else it is read as it is.
         then
            is_Made := True;
         end if;
      end loop;

      if is_Made
      then
         Switches.append ("-I" & Emptied);     -- Ahead of those of the options.
      end if;

      if not as_GNU
      then
         Switches.append ("-U__GNUC__");
         Switches.append ("-U__GNUC_MINOR__");
         Switches.append ("-U__GNUC_PATCHLEVEL__");
         Switches.append ("-U__GNUG__");

         Switches.append ("-U__has_attribute");                -- Each is told as 0, rather than undefined, as the
         Switches.append ("-D__has_attribute(x)=0");           -- C++ library tests some of them without asking
         Switches.append ("-U__has_cpp_attribute");            -- whether they are defined.
         Switches.append ("-D__has_cpp_attribute(x)=0");
         Switches.append ("-U__has_builtin");
         Switches.append ("-D__has_builtin(x)=0");
      end if;

      for Each of Words_of (Options)
      loop
         if         Each'Length > 2
           and then (Each (Each'First .. Each'First + 1) = "-I" or else is_Passed (Each))
           and then (   as_GNU
                     or else Index (Each, "-D__GNU") /= Each'First)     -- As '-D__GNUC__=16', which goes with '-compiler-macros'.
         then
            Switches.append (Each);
         end if;
      end loop;

      for Each of Includes
      loop
         append (Input,   "#if __has_include (<" & Each & ">)" & LF     -- As one which is not found would stop gcc.
                        & "#include <"          & Each & ">"  & LF
                        & "#endif"                             & LF);
      end loop;

      return Result : constant Header.Definition_Map := asked_Macros (Switches, Language => (if is_CPP then "c++" else "c"),
                                                                                Input    => to_String (Input),
                                                                                Emptied  => Emptied)
      do
         if ada.Directories.exists (Emptied)
         then
            ada.Directories.delete_Tree (Emptied);
         end if;
      end return;
   end included_Macros;



   function wrapper_Macros (Filename : in String;   Options : in String) return Header.Definition_Map
   is
      Switches : constant Filenames.Vector     := wrapper_Switches (Filename, Options);
      Language : constant String               := (if is_CPP (Options) then "c++" else "c");
      Library  : constant Header.Definition_Map := asked_Macros (Switches, Language, Input => Includes (C_Headers));
   begin
      return Result : Header.Definition_Map := asked_Macros (Switches, Language, Input => "#include """ & wrapper_Name (Filename, Options) & """" & LF)
      do
         for Each in Library.iterate
         loop
            if         Result.contains (Header.Definition_Maps.Key (Each))
              and then Result (Header.Definition_Maps.Key (Each)) = Header.Definition_Maps.Element (Each)
            then
               Result.delete (Header.Definition_Maps.Key (Each));
            end if;
         end loop;
      end return;
   end wrapper_Macros;



   function syntax_Output (Headers : in Filenames.Vector;
                           Options : in String;
                           in_CPP  : in Boolean) return String
   --
   -- What gcc tells, or g++ where in C++, as it compiles the Headers, each by its absolute name,
   -- in turn, with the '-I' folders and the '-D' and '-U' macros of the Options, and in C++
   -- their standard, but that of GNU, as the wrapper is compiled (wrapper_Switches). "" where it
   -- can not be run.
   --
   is
      use GNAT.OS_Lib;

      Switches :         Filenames.Vector;
      Input    :         unbounded_String;
      Program  :         GNAT.OS_Lib.String_Access := Locate_Exec_On_Path ("env");     -- As gcc is given 'LC_ALL=C', so that its quotes are plain.
      Status   : aliased Integer := 1;
      Output   :         unbounded_String;
   begin
      Switches.append ("LC_ALL=C");
      Switches.append (if in_CPP then "g++" else "gcc");
      Switches.append ("-fsyntax-only");
      Switches.append ("-fdiagnostics-column-unit=byte");     -- Rather than a tab to the next stop.

      if not in_CPP
      then
         Switches.append ("-Werror=implicit-int");     -- As gcc before 14 but warns of it.
      end if;

      for Each of Words_of (Options)
      loop
         if         Each'Length > 2
           and then (Each (Each'First .. Each'First + 1) = "-I" or else is_Passed (Each))
         then
            Switches.append (Each);

         elsif      in_CPP
           and then Each'Length > 8
           and then Each (Each'First .. Each'First + 7) = "-std=c++"
         then
            Switches.append ("-std=gnu" & Each (Each'First + 6 .. Each'Last));
         end if;
      end loop;

      Switches.append ("-x");
      Switches.append (if in_CPP then "c++" else "c");
      Switches.append ("-");

      for Each of Headers
      loop
         append (Input, "#include """ & Each & '"' & LF);
      end loop;

      declare
         Arguments : Argument_List (1 .. Natural (Switches.Length));
      begin
         for Each in Arguments'Range
         loop
            Arguments (Each) := new String'(Switches (Each));
         end loop;

         if Program /= null
         then
            begin
               Output := to_unbounded_String (GNAT.Expect.Get_Command_Output (Program.all, Arguments,
                                                                              Input      => to_String (Input),
                                                                              Status     => Status'Access,
                                                                              Err_To_Out => True));
            exception
               when GNAT.Expect.Invalid_Process =>
                  null;     -- So there are none.
            end;
         end if;

         for Each of Arguments
         loop
            free (Each);
         end loop;
      end;

      free (Program);
      return to_String (Output);
   end syntax_Output;



   function syntax_Errors (Headers : in     Filenames.Vector;
                           Options : in     String;
                           Stops   :    out Header.Name_Set) return Natural
   is
      Marker : constant String := ": error: ";
      Fatal  : constant String := ": fatal error: ";
      Lines  : constant String := syntax_Output (Headers, Options, in_CPP => True);
      First  :          Positive := Lines'First;
      Last   :          Natural;
      Result :          Natural := 0;
   begin
      Stops.clear;

      while First <= Lines'Last
      loop
         Last := Index (Lines, [1 => LF], From => First);
         Last := (if Last = 0 then Lines'Last else Last - 1);

         declare
            Stop : constant Natural := Index (Lines (First .. Last), Fatal);
         begin
            if Stop /= 0
            then
               Stops.include (Lines (Stop + Fatal'Length .. Last));

            elsif Index (Lines (First .. Last), Marker) /= 0
            then
               Result := Result + 1;
            end if;
         end;

         First := Last + 2;
      end loop;

      return Result;
   end syntax_Errors;



   function unknown_Names (Headers  : in     Filenames.Vector;
                           Options  : in     String;
                           Stops    :    out Header.Name_Set;
                           Standard :    out Header.Definition_Map) return Header.Name_Set
   is
      Result : Header.Name_Set;
   begin
      Stops   .clear;
      Standard.clear;

      declare
         Lines : constant String := syntax_Output (Headers, Options, in_CPP => False);
         First : Positive        := Lines'First;
         Last  : Natural;

         Read_File : unbounded_String;     -- That which add_Ahead read last,
         Read_Text : unbounded_String;     -- and its text.


         procedure add_Quoted (Message : in String;   Ahead : in String;   After : in String)
         --
         -- Adds the name between the quotes of the Message, where it begins with Ahead, and they
         -- are followed by After.
         --
         is
            Close : Natural;
         begin
            if         Message'Length > Ahead'Length
              and then Message (Message'First .. Message'First + Ahead'Length - 1) = Ahead
            then
               Close := Index (Message, "'", From => Message'First + Ahead'Length);

               if         Close > Message'First + Ahead'Length
                 and then Message'Last - Close >= After'Length
                 and then Message (Close + 1 .. Close + After'Length) = After
               then
                  Result.include (Message (Message'First + Ahead'Length .. Close - 1));
               end if;
            end if;
         end add_Quoted;


         Blanks : constant ada.Strings.Maps.Character_Set := ada.Strings.Maps.to_Set (' ' & ASCII.HT);


         function is_Named (Each : in Character) return Boolean
         is (Each in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '_');


         function line_At (Place : in String;   Column : out Natural) return String
         --
         -- The line of the Place ('file:line:column'), as its file has it, and the Column, else ""
         -- and 0.
         --
         is
            Last_Colon : constant Natural := Index (Place, ":", Going => ada.Strings.Backward);
            Line       : constant Natural := (if Last_Colon <= Place'First then 0 else Index (Place (Place'First .. Last_Colon - 1), ":", Going => ada.Strings.Backward));
         begin
            Column := 0;

            if Line <= Place'First
            then
               return "";
            end if;

            declare
               File : constant String := Place (Place'First .. Line - 1);
            begin
               if Read_File /= File
               then
                  Read_File := to_unbounded_String (File);
                  Read_Text := to_unbounded_String (text_File.load (File));
               end if;

               declare
                  Text   : constant String   := to_String (Read_Text);
                  Number : constant Positive := Positive'Value (Place (Line + 1 .. Last_Colon - 1));
                  Start  :          Natural  := Text'First;
               begin
                  for Each in 2 .. Number
                  loop
                     Start := Index (Text, [1 => LF], From => Start);

                     if Start = 0     -- No more lines.
                     then
                        return "";
                     end if;

                     Start := Start + 1;
                  end loop;

                  declare
                     Line_End : constant Natural := Index (Text, [1 => LF], From => Start);
                  begin
                     Column := Positive'Value (Place (Last_Colon + 1 .. Place'Last));
                     return Text (Start .. (if Line_End = 0 then Text'Last else Line_End - 1));
                  end;
               end;
            end;

         exception
            when ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error | ada.Strings.Index_Error | Constraint_Error =>
               Column := 0;     -- As where the file is gone, or has not the place, or that is not of numbers.
               return "";
         end line_At;


         procedure add_Ahead (Place : in String;   Message : in String)
         --
         -- Adds the name which ends just ahead of the Place ('file:line:column'), where the Message
         -- is that something is expected, and the name is alone at the start of its line, but for
         -- blanks: gcc reads a macro which it does not know there, as Xaw3d's XawInit.h has
         -- Xfuncproto.h's _XFUNCPROTOBEGIN, or fann_cascade.h fann.h's FANN_EXTERNAL ahead of
         -- 'void', as the declaration of a variable, and tells that a ';' is expected after it.
         --
         is
            Expected : constant String := "expected ";
            Column   :          Natural;
         begin
            if        Message'Length <= Expected'Length
              or else Message (Message'First .. Message'First + Expected'Length - 1) /= Expected
            then
               return;
            end if;

            declare
               Line : constant String := line_At (Place, Column);
               Name : constant String := (if Column = 0 then ""
                                          else Trim (Line (Line'First .. Natural'Min (Line'First + Column - 2, Line'Last)),
                                                     Left  => Blanks,
                                                     Right => Blanks));
            begin
               if         Name /= ""
                 and then (for all Each of Name => is_Named (Each))
               then
                  Result.include (Name);
               end if;
            end;
         end add_Ahead;


         procedure add_Head (Place : in String;   Message : in String)
         --
         -- Adds the name at the Place, where the Message is that the return type of a function
         -- defaults to 'int', and arguments follow the name: gcc reads a macro which it does not
         -- know at the start of a declaration, with its arguments, ahead of the members of a
         -- structure, as the definition of a function in the style of K&R, and tells no name, as
         -- of php's ext/libxml/php_libxml.h's 'ZEND_BEGIN_MODULE_GLOBALS(libxml)', of zend_API.h,
         -- after which it tells of no name either, until the end of the header.
         --
         is
            Defaults : constant String := "return type defaults to 'int'";
            Column   :          Natural;
         begin
            if        Message'Length < Defaults'Length
              or else Message (Message'First .. Message'First + Defaults'Length - 1) /= Defaults
            then
               return;
            end if;

            declare
               Line  : constant String  := line_At (Place, Column);
               First : constant Natural := Line'First + Column - 1;
               Last  :          Natural := First - 1;
            begin
               if        Column = 0
                 or else First > Line'Last
                 or else Line (First) not in 'A' .. 'Z' | 'a' .. 'z' | '_'
               then
                  return;
               end if;

               while Last < Line'Last and then is_Named (Line (Last + 1))
               loop
                  Last := Last + 1;
               end loop;

               declare
                  After : constant String := Trim (Line (Last + 1 .. Line'Last), Left => Blanks, Right => ada.Strings.Maps.Null_Set);
               begin
                  if         After /= ""
                    and then After (After'First) = '('
                  then
                     Result.include (Line (First .. Last));
                  end if;
               end;
            end;
         end add_Head;

      begin
         while First <= Lines'Last
         loop
            Last := Index (Lines, [1 => LF], From => First);
            Last := (if Last = 0 then Lines'Last else Last - 1);

            declare
               Marker  : constant String  := ": error: ";
               Fatal   : constant String  := ": fatal error: ";
               Noted   : constant String  := ": note: '";
               Warned  : constant String  := ": warning: '";
               Defined : constant String  := "' is defined in header '<";
               Error   : constant Natural := Index (Lines (First .. Last), Marker);
               Stop    : constant Natural := Index (Lines (First .. Last), Fatal);
               Note    : constant Natural := Index (Lines (First .. Last), Noted);
               Warning : constant Natural := Index (Lines (First .. Last), Warned);
            begin
               -- Of a structure which a header uses without including the header which declares
               -- it, so that its parameter is of another, local to it, and the wrapper's call
               -- fails, as avtp_aaf.h's avtp_stream_pdu, of avtp.h: "'struct avtp_stream_pdu'
               -- declared inside parameter list will not be visible outside of this definition or
               -- declaration".
               --
               if Warning /= 0
               then
                  add_Quoted (Lines (Warning + Warned'Length - 1 .. Last), Ahead => "'struct ", After => " declared inside parameter list");
                  add_Quoted (Lines (Warning + Warned'Length - 1 .. Last), Ahead => "'union ",  After => " declared inside parameter list");
                  add_Quoted (Lines (Warning + Warned'Length - 1 .. Last), Ahead => "'enum ",   After => " declared inside parameter list");

               elsif Error /= 0
               then
                  add_Quoted (Lines (Error + Marker'Length .. Last), Ahead => "unknown type name '", After => "");
                  add_Quoted (Lines (Error + Marker'Length .. Last), Ahead => "'",                   After => " undeclared here");

                  -- A macro which it does not know at the start of a declaration, with its
                  -- arguments, as z3_api.h's 'DEFINE_TYPE (Z3_symbol);', of z3_macros.h, which
                  -- gcc reads as a function.
                  --
                  add_Quoted (Lines (Error + Marker'Length .. Last), Ahead => "type defaults to 'int' in declaration of '", After => "");

                  -- One with its arguments where the name of a function is, as cblas_f77.h's
                  -- 'void F77_GLOBAL (sdot, SDOT) (...)', of the cblas_mangling.h which it does
                  -- not include, which gcc reads as a function of those parameters which returns
                  -- a function, as C has none.
                  --
                  add_Quoted (Lines (Error + Marker'Length .. Last), Ahead => "'", After => " declared as function returning a function");
                  add_Ahead  (Lines (First .. Error - 1),           Lines (Error + Marker'Length .. Last));
                  add_Head   (Lines (First .. Error - 1),           Lines (Error + Marker'Length .. Last));

               elsif Stop /= 0
               then
                  Stops.include (Lines (Stop + Fatal'Length .. Last));

               elsif Note /= 0     -- Of a name of the C library: "'uint64_t' is defined in header '<stdint.h>'; this is probably fixable by ...".
               then
                  declare
                     Name_First : constant Positive := Note + Noted'Length;
                     Name_End   : constant Natural  := Index (Lines (Name_First .. Last), Defined);
                  begin
                     if Name_End > Name_First
                     then
                        declare
                           Name     : constant String   := Lines (Name_First .. Name_End - 1);
                           File     : constant Positive := Name_End + Defined'Length;
                           File_End : constant Natural  := Index (Lines (File .. Last), ">'");
                        begin
                           if File_End > File     -- Of a name in the body of a function too, as 'NULL', as the wrapper fails at it as well.
                           then
                              Standard.include (Name, Lines (File .. File_End - 1));
                           end if;
                        end;
                     end if;
                  end;
               end if;
            end;

            First := Last + 2;
         end loop;
      end;

      return Result;
   end unknown_Names;



   function unknown_Names (Headers : in     Filenames.Vector;
                           Options : in     String;
                           Stops   :    out Header.Name_Set) return Header.Name_Set
   is
      Standard : Header.Definition_Map;
   begin
      return unknown_Names (Headers, Options, Stops, Standard);
   end unknown_Names;


end swig4ada_GUI.Compiler;
