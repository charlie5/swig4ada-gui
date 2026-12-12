with
     swig4ada_GUI.Generator,
     swig4ada_GUI.Header,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Characters.latin_1,
     ada.Directories,
     ada.Strings.fixed,
     ada.Strings.maps;


package body swig4ada_GUI.Module
is
   use
        swig4ada_GUI.Filenames,

        ada.Characters.latin_1,
        ada.Strings.fixed,
        ada.Strings.unbounded;


   Blanks : constant ada.Strings.maps.Character_set := ada.Strings.maps.to_Set (' ' & HT & CR);


   procedure read_Options (Options : in String;   Folder : in String;
                                                  Module : in out Item)
   --
   -- Those which tell of the output, rather than of how the module is read, are passed over.
   --
   is
      use GNAT.OS_Lib;

      the_Arguments : Argument_List := Generator.to_Arguments (Options);
      is_Value      : Boolean       := False;     -- The argument is that of the option before.
   begin
      for Each of the_Arguments
      loop
         declare
            Argument : String renames Each.all;


            function is_For (Option : in String) return Boolean
            is (Argument'Length > Option'Length and then Head (Argument, Option'Length) = Option);

         begin
            if is_Value
            then
               Module.Options.append (Argument);
               is_Value := False;

            elsif Argument = "-c++"
            then
               Module.is_CPP := True;

            elsif is_For ("-I")
            then
               add (absolute (Tail (Argument, Argument'Length - 2), Folder), To => Module.Folders);

            elsif        is_For ("-D")
                 or else Argument = "-cpperraswarn"
            then
               Module.Options.append (Argument);

            elsif Argument = "-namespace"
            then
               Module.Options.append (Argument);
               is_Value := True;
            end if;
         end;
      end loop;

      for Each of the_Arguments
      loop
         free (Each);
      end loop;
   end read_Options;



   function Name_in (Line : in String;   Directive : in String) return String
   is
      Trimmed : constant String := trim (Line, Blanks, Blanks);
   begin
      if        Trimmed'Length <= Directive'Length
        or else Head (Trimmed, Directive'Length) /= Directive
      then
         return "";
      end if;

      declare
         Rest    : constant String  := trim (Trimmed (Trimmed'First + Directive'Length .. Trimmed'Last), Blanks, Blanks);
         Options : constant Natural := (if Rest (Rest'First) = '(' then Index (Rest, ")")     -- As %import(module="foo") "foo.h".
                                                                   else Rest'First - 1);
         Name    : constant String  := trim (Rest (Natural'Max (Options, Rest'First - 1) + 1 .. Rest'Last), Blanks, Blanks);
      begin
         if Name = ""
         then
            return "";
         end if;

         case Name (Name'First)
         is
            when '"' | '<' =>
               declare
                  Last : constant Natural := Index (Name, (if Name (Name'First) = '"' then """" else ">"), From => Name'First + 1);
               begin
                  return (if Last = 0 then "" else Name (Name'First + 1 .. Last - 1));
               end;

            when others =>
               declare
                  Last : constant Natural := Index (Name, Blanks);
               begin
                  return Name (Name'First .. (if Last = 0 then Name'Last else Last - 1));
               end;
         end case;
      end;
   end Name_in;



   function included_File (Name : in String;   Folder  : in String;
                                                Options : in String;
                                                Library : in String) return String
   is
      the_Module : Item;     -- For the folders which its options name.
      Folders    : Filenames.Vector;
   begin
      if Name = ""
      then
         return "";
      end if;

      read_Options (Options, Folder, the_Module);

      Folders.append (Folder);
      Folders.append (the_Module.Folders);

      if Library /= ""
      then
         Folders.append (Library & "/ada");
         Folders.append (Library);
      end if;

      Folders.append (system_Folders);

      for Each of Folders
      loop
         if is_Readable (absolute (Name, Each))
         then
            return absolute (Name, Each);
         end if;
      end loop;

      return "";
   end included_File;



   function module_of (Filename : in String;   Options   : in String;
                                                the_Text  : in String;
                                                has_Text  : in Boolean;
                                                find_Kind : in Boolean) return Item
   --
   -- That of the interface file, whose text is the_Text where it has a text, else that of the
   -- file. Whether it is of C++ is worked out only to find_Kind, as that reads each header.
   --
   is
      Result   : Item;
      the_Name : constant String := absolute (Filename);
      Visited  :          Filenames.Vector;


      function found_File (Name : in String;   Folder : in String) return String
      --
      -- The absolute name of a file which is included from one in the Folder, or "" when it can
      -- not be found, as is so of the library files of swig4ada. A folder which the options
      -- ought to have named is added to those of the module.
      --
      is
         Beside : constant String := absolute (Name, Folder);
      begin
         if is_Readable (Beside)
         then
            return Beside;
         end if;

         for Each of Result.Folders
         loop
            if is_Readable (absolute (Name, Each))
            then
               return absolute (Name, Each);
            end if;
         end loop;

         for Each of system_Folders
         loop
            if is_Readable (absolute (Name, Each))
            then
               add (Each, To => Result.Folders);
               return absolute (Name, Each);
            end if;
         end loop;

         return "";
      end found_File;


      procedure read (Filename : in String;   is_Imported : in Boolean)
      --
      -- The file is an interface file, be it that of the module or one which that includes.
      --
      is
         Text   : constant String   := Header.without_Comments (if   has_Text and then Filename = the_Name
                                                                then the_Text
                                                                else text_File.load (Filename));
         Folder : constant String   := ada.Directories.containing_Directory (Filename);
         First  :          Positive := Text'First;
         Last   :          Natural;


         procedure read_Include (Name : in String;   is_Import : in Boolean)
         is
            Found : constant String := (if Name = "" then "" else found_File (Name, Folder));
         begin
            if Found = ""
            then
               null;

            elsif ada.Directories.Extension (Found) in "i" | "swg"
            then
               if not Visited.contains (Found)
               then
                  Visited.append (Found);
                  read (Found, is_Imported => is_Imported or is_Import);     -- A module which this one imports binds its headers too.
               end if;

            elsif is_Import
            then
               add (Found, To => Result.Known);

            else
               add (Found, To => Result.Bound);

               if is_Imported
               then
                  add (Found, To => Result.Imported);
               end if;

               Result.is_CPP :=         Result.is_CPP
                                or else (find_Kind and then Header.to_Header (text_File.load (Found)).is_CPP);
            end if;
         end read_Include;

      begin
         while First <= Text'Last
         loop
            Last := Index (Text, [1 => LF], From => First);

            if Last = 0
            then
               Last := Text'Last + 1;
            end if;

            declare
               Line : String renames Text (First .. Last - 1);
            begin
               read_Include (Name_in (Line, "%include"), is_Import => False);
               read_Include (Name_in (Line, "%import"),  is_Import => True);

               if         Result.Name = ""
                 and then Filename    = the_Name     -- That of a file which is included does not count.
               then
                  Result.Name := to_unbounded_String (Name_in (Line, "%module"));
               end if;
            end;

            First := Last + 1;
         end loop;
      end read;

   begin
      Result.Filename := to_unbounded_String (the_Name);

      read_Options (Options, Folder => ada.Directories.containing_Directory (the_Name),
                             Module => Result);
      Visited.append (the_Name);
      read (the_Name, is_Imported => False);

      return Result;
   end module_of;



   function to_Module (Filename : in String;   Options : in String) return Item
   is (module_of (Filename, Options, the_Text  => "",
                                     has_Text  => False,
                                     find_Kind => True));



   function Headers_of (Filename : in String;   Options : in String;
                                                 Text    : in String) return Filenames.Vector
   is
      the_Module : constant Item := module_of (Filename, Options, the_Text  => Text,
                                                                  has_Text  => True,
                                                                  find_Kind => False);
      Result     :          Filenames.Vector := the_Module.Bound;
   begin
      for Each of the_Module.Known
      loop
         Result.append (Each);
      end loop;

      return Result;
   end Headers_of;


end swig4ada_GUI.Module;
