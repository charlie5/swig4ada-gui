with
     swig4ada_GUI.Generator,
     swig4ada_GUI.Module,
     swig4ada_GUI.saved_Options,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Characters.latin_1,
     ada.Containers.indefinite_hashed_Sets,
     ada.Directories,
     ada.environment_Variables,
     ada.Strings.fixed,
     ada.Strings.Hash,
     ada.Strings.maps.constants;


package body swig4ada_GUI.Compiler
is
   use
        ada.Directories,
        ada.Strings.fixed,
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;



   function Words_of (Options : in String) return Filenames.Vector
   --
   -- The arguments of the Options, as swig4ada is given them.
   --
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



   function Packages_in (Messages : in String) return Filenames.Vector
   --
   -- The names of the files of the packages which the Messages tell of creating, less the
   -- '.ads', as swig4ada names them: in lower case, with a '-' for each '.'.
   --
   is
      use ada.Strings.maps;

      Prefix : constant String := "Creating package '";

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



   function module_Folders (Filename : in String;   Options : in String) return Filenames.Vector
   --
   -- Where the specs of the modules which the interface file imports by their interface files
   -- are, found as swig4ada finds those: from its own folder, else from each '-I' folder.
   --
   is
      Folder   : constant String := containing_Directory (Filename);
      Text     : constant String := text_File.load (Filename);

      Includes : Filenames.Vector;
      Result   : Filenames.Vector;
      First    : Positive := Text'First;
      Last     : Natural;


      procedure add (Imported : in String)
      is
         procedure try (Candidate : in String)
         is
         begin
            if Filenames.is_Readable (Candidate)
            then
               Filenames.add (specs_Folder (Candidate, saved_Options.Options (of_File => Candidate)),
                              To => Result);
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

      return Result;
   end module_Folders;



   function to_Plan (Filename : in String;
                     Options  : in String;
                     Messages : in String;
                     Since    : in ada.Calendar.Time;
                     Support  : in String) return Plan
   is
      Folder : constant String := containing_Directory (Filename);
      Result :          Plan;
   begin
      Result.Wrapper := to_unbounded_String (wrapper_Name (Filename, Options));
      Result.is_CPP  := is_CPP (Options);

      for Each of Words_of (Options)
      loop
         if Each'Length > 2
         then
            if    Each (Each'First .. Each'First + 1) = "-I"
            then
               Result.Switches.append ("-I" & Filenames.absolute (Each (Each'First + 2 .. Each'Last), Folder));

            elsif Each (Each'First .. Each'First + 1) = "-D"
            then
               Result.Switches.append (Each);     -- As the headers are to be read as swig4ada read them.
            end if;
         end if;
      end loop;

      Result.Switches.append ("-I" & Folder);     -- As where the wrapper is elsewhere ('-o').

      Filenames.add (specs_Folder (Filename, Options), To => Result.Folders);

      for Each of module_Folders (Filename, Options)
      loop
         Filenames.add (Each, To => Result.Folders);
      end loop;

      Filenames.add (Support, To => Result.Folders);

      Result.Specs := Specs_in (specs_Folder (Filename, Options),
                                Packages_in  (Messages),
                                Since);
      return Result;
   end to_Plan;



   function project_Text (the_Plan : in Plan) return String
   is
      function Quoted (Text : in String) return String     -- As a string of a project.
      is
         Result : unbounded_String;
      begin
         for Each of Text
         loop
            append (Result, (if Each = '"' then """""" else [1 => Each]));
         end loop;

         return '"' & to_String (Result) & '"';
      end Quoted;


      Folders : unbounded_String;
   begin
      for Each of the_Plan.Folders
      loop
         append (Folders, (if Folders = "" then "" else "," & LF & "                        ") & Quoted (Each));
      end loop;

      return   "project Check is"                                                                                  & LF
             & "   for Languages   use (""Ada"");"                                                                 & LF
             & "   for Source_Dirs use (" & to_String (Folders) & ");"                                             & LF
             & "   for Object_Dir  use ""objects"";"                                                               & LF
             &                                                                                                       LF
             & "   package Compiler is"                                                                            & LF
             & "      for Default_Switches (""Ada"") use (""-gnatc"", ""-gnat2022"", ""-gnatws"", ""-gnatef"");"   & LF
             & "   end Compiler;"                                                                                  & LF
             & "end Check;"                                                                                        & LF;
   end project_Text;



   function Commands (the_Plan : in Plan;   Project : in String) return Command_Vector
   is
      use Generator;

      Folder : constant String := containing_Directory (Project);

      Result : Command_Vector;
      Line   : unbounded_String;
   begin
      Line := to_unbounded_String (  "env LC_ALL=C "
                                   & (if the_Plan.is_CPP then "g++ -fno-access-control" else "gcc")     -- As the manual says, for members which are not public.
                                   & " -c -w -fdiagnostics-plain-output");

      for Each of the_Plan.Switches
      loop
         append (Line, " " & to_Option (Each));
      end loop;

      append (Line, " " & to_Option (to_String (the_Plan.Wrapper)) & " -o " & to_Option (Folder & "/wrapper.o"));
      Result.append (to_String (Line));

      if not the_Plan.Specs.is_Empty
      then
         Line := to_unbounded_String ("env LC_ALL=C gprbuild -q -c -u -k -j0 -P " & to_Option (Project));

         for Each of the_Plan.Specs
         loop
            append (Line, " " & to_Option (Each));
         end loop;

         Result.append (to_String (Line));
      end if;

      return Result;
   end Commands;



   function Errors_in (Output : in String;   Folder : in String) return String
   is
      package String_Sets is new ada.Containers.indefinite_hashed_Sets (String,
                                                                         ada.Strings.Hash,
                                                                         "=");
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



   function check_Folder return String
   is
      use ada.Strings;

      Process : constant String := trim (GNAT.OS_Lib.pid_to_Integer (GNAT.OS_Lib.current_process_Id)'Image, Left);
   begin
      return ada.environment_Variables.Value ("TMPDIR", Default => "/tmp") & "/swig4ada_gui-" & Process;
   end check_Folder;


end swig4ada_GUI.Compiler;
