with
     swig4ada_GUI.text_File,

     GNAT.Expect,
     GNAT.OS_Lib,

     ada.Calendar,
     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Containers,
     ada.Containers.indefinite_ordered_Maps,
     ada.Directories,
     ada.Environment_Variables,
     ada.Strings.fixed,
     ada.Strings.maps,
     ada.Strings.unbounded;


package body swig4ada_GUI.pkg_Config
is
   use ada.Characters.latin_1,
       ada.Strings.fixed,
       ada.Strings.unbounded;

   use type ada.Containers.Count_Type;

   package Folder_Maps is new ada.Containers.indefinite_ordered_Maps (String, Filenames.Vector, "=" => Filenames.Vectors."=");
   package Value_Maps  is new ada.Containers.indefinite_ordered_Maps (String, String);

   Blanks : constant ada.Strings.maps.Character_Set := ada.Strings.maps.to_Set (' ' & HT & CR);
   Spaces : constant ada.Strings.maps.Character_Set := ada.Strings.maps.to_Set (' ' & HT & CR & LF);     -- With the line end.

   own_Folders  : Folder_Maps.Map;      -- Of each package, those which its own Cflags give,
   all_Folders  : Folder_Maps.Map;      -- with those of the packages which it requires, of those asked of pkg-config;
   Packages_in  : Folder_Maps.Map;      -- of each of those folders but the system's, the packages which give it;
   by_Name      : Folder_Maps.Map;      -- of each header asked for, the answer of a package whose own folders have it,
   Found        : Folder_Maps.Map;      -- and with the includer's folder, the answer;
   Stems        : Folder_Maps.Map;      -- of each stem of a name of a package (stem_Of), the packages which have it;
   Aliases      : Filenames.Vector;     -- the packages whose files are links to another's, as python3.pc is to python-3.14.pc;
   Versions     : Value_Maps.Map;       -- of each package, its version;
   Libraries    : Value_Maps.Map;       -- of each package, as pkg-config gives them, of those asked of it,
   Publics      : Folder_Maps.Map;      -- and the packages which it requires,
   Privates     : Folder_Maps.Map;      -- and those which it requires only for its library;
   Linked       : Filenames.Vector;     -- the folders which the Libs of all the packages give ('-L');
   Givers       : Folder_Maps.Map;      -- of each library which the Libs of a package name first ('-lX'), the packages which so give it;
   System_Only  : Folder_Maps.Map;      -- of each name less 'lib', '-', '_', '.' and case (plain_Of), the packages of it whose own folders are but the system's;
   read_State   : unbounded_String;     -- for the folders of the packages, and their times, when they were read (State_of),
   is_Read      : Boolean := False;     -- once they have been.

   system_Folders : constant Filenames.Vector := Filenames.system_Folders;     -- Named, as a loop over a function's result loses its elements.

   own_Path     : unbounded_String;     -- That of pkg-config itself,
   is_Path_Told : Boolean := False;     -- once it has told it.



   function asked (Arguments : in     Filenames.Vector;
                   Status    :    out Integer) return String
   --
   -- What pkg-config tells with the Arguments, else "", with a Status of 1, where it can not
   -- be run.
   --
   is
      use GNAT.OS_Lib;

      Program : GNAT.OS_Lib.String_Access := Locate_Exec_On_Path ("pkg-config");
      List    : Argument_List (1 .. Natural (Arguments.Length));
      Result  : unbounded_String;
      Told    : aliased Integer           := 1;
   begin
      for Each in List'Range
      loop
         List (Each) := new String'(Arguments (Each));
      end loop;

      if Program /= null
      then
         begin
            Result := to_unbounded_String (GNAT.Expect.Get_Command_Output (Program.all, List,
                                                                           Input  => "",
                                                                           Status => Told'Access));
         exception
            when GNAT.Expect.Invalid_Process =>
               Told := 1;
         end;
      end if;

      free (Program);

      for Each of List
      loop
         free (Each);
      end loop;

      Status := Told;

      return to_String (Result);
   end asked;



   function include_Folders (Cflags : in String;   Option : in String := "-I") return Filenames.Vector
   --
   -- Those of each '-I' of the Cflags, as '-I/usr/include/glib-2.0', '-I "/opt/my lib"' (as
   -- a file of a package has it) or '-I/opt/my\ lib' (as pkg-config tells it); or of another
   -- Option, as '-L' of the Libs.
   --
   is
      Result  : Filenames.Vector;
      Words   : Filenames.Vector;
      Word    : unbounded_String;
      Quoted  : Boolean  := False;
      in_Word : Boolean  := False;
      Each    : Positive := Cflags'First;
   begin
      while Each <= Cflags'Last
      loop
         if Cflags (Each) = '"'
         then
            Quoted  := not Quoted;
            in_Word := True;

         elsif         Cflags (Each) = '\'
              and then Each < Cflags'Last
         then
            Each := Each + 1;
            append (Word, Cflags (Each));
            in_Word := True;

         elsif         not Quoted
              and then ada.Strings.maps.is_In (Cflags (Each), Spaces)
         then
            if in_Word
            then
               Words.append (to_String (Word));
               Word    := null_unbounded_String;
               in_Word := False;
            end if;

         else
            append (Word, Cflags (Each));
            in_Word := True;
         end if;

         Each := Each + 1;
      end loop;

      if in_Word
      then
         Words.append (to_String (Word));
      end if;

      for Each in Words.first_Index .. Words.last_Index
      loop
         declare
            Word : constant String := Words (Each);
         begin
            if         Word'Length > 2
              and then Word (Word'First .. Word'First + 1) = Option
            then
               Filenames.add (Filenames.absolute (Word (Word'First + 2 .. Word'Last)), To => Result);

            elsif         Word = Option
                 and then Each < Words.last_Index
            then
               Filenames.add (Filenames.absolute (Words (Each + 1)), To => Result);
            end if;
         end;
      end loop;

      return Result;
   end include_Folders;



   function stem_Of (Name : in String) return String
   is
      Lower : constant String := ada.Characters.handling.to_Lower (Name);
      First : Positive        := Lower'First;
      Last  : Natural         := Lower'Last;
   begin
      if         Lower'Length > 3
        and then Lower (First .. First + 2) = "lib"
      then
         First := First + 3;
      end if;

      while     Last >= First
        and then Lower (Last) in '0' .. '9' | '.' | '-' | '_'
      loop
         Last := Last - 1;
      end loop;

      return Lower (First .. Last);
   end stem_Of;



   function plain_Of (Name : in String) return String
   --
   -- The Name less a 'lib' ahead, '-', '_', '.' and case, but with its digits: 'adwaitaqt6' of
   -- 'adwaita-qt6' and of 'AdwaitaQt6'.
   --
   is
      Lower  : constant String   := ada.Characters.handling.to_Lower (Name);
      First  : constant Positive := (if         Lower'Length > 3
                                       and then Lower (Lower'First .. Lower'First + 2) = "lib" then Lower'First + 3
                                                                                              else Lower'First);
      Result : String (1 .. Lower'Length);
      Last   : Natural := 0;
   begin
      for Each of Lower (First .. Lower'Last)
      loop
         if Each not in '-' | '_' | '.'
         then
            Last          := Last + 1;
            Result (Last) := Each;
         end if;
      end loop;

      return Result (1 .. Last);
   end plain_Of;



   function is_Later (Version : in String;   Than : in String) return Boolean
   --
   -- Whether the Version is later than the other, by each part between dots, as a number where
   -- both parts are numbers ('3.14' is later than '3.9'), and else as text.
   --
   is
      function Part (Text : in String;   First : in Positive) return String
      is
         Dot : constant Natural := Index (Text (First .. Text'Last), ".");
      begin
         return Text (First .. (if Dot = 0 then Text'Last else Dot - 1));
      end Part;


      function is_Number (Text : in String) return Boolean
      is (Text /= "" and then Text'Length <= 9 and then (for all Each of Text => Each in '0' .. '9'));


      First      : Positive := Version'First;
      Than_First : Positive := Than   'First;

   begin
      loop
         if Than_First > Than'Last
         then
            return First <= Version'Last;     -- As '1.2.1' is later than '1.2'.

         elsif First > Version'Last
         then
            return False;
         end if;

         declare
            Mine   : constant String := Part (Version, First);
            Theirs : constant String := Part (Than,    Than_First);
         begin
            if Mine /= Theirs
            then
               if is_Number (Mine) and then is_Number (Theirs)
               then   return Natural'Value (Mine) > Natural'Value (Theirs);
               else   return Mine > Theirs;
               end if;
            end if;

            First      := First      + Mine  'Length + 1;
            Than_First := Than_First + Theirs'Length + 1;
         end;
      end loop;
   end is_Later;



   procedure read_Package (Filename : in String)
   --
   -- Adds the own folders of the package of the file ('glib-2.0.pc'), unless one of its name
   -- has been read, as pkg-config takes the first which it finds along its path. Its variables
   -- are expanded as they are defined, which is ahead of their use.
   --
   is
      Name   : constant String := ada.Directories.base_Name (Filename);
      Values : Value_Maps.Map;


      function expanded (Text : in String) return String
      is
         Result : unbounded_String;
         First  : Positive := Text'First;
      begin
         loop
            declare
               Start : constant Natural := Index (Text, "${", From => First);
               Last  : constant Natural := (if Start = 0 then 0 else Index (Text, "}", From => Start));
            begin
               if Last = 0
               then
                  append (Result, Text (First .. Text'Last));
                  return to_String (Result);
               end if;

               append (Result, Text (First .. Start - 1));

               if Values.contains (Text (Start + 2 .. Last - 1))
               then
                  append (Result, Values (Text (Start + 2 .. Last - 1)));
               end if;

               First := Last + 1;
            end;
         end loop;
      end expanded;


   begin
      if own_Folders.contains (Name)
      then
         return;
      end if;

      own_Folders.insert (Name, Filenames.Vectors.empty_Vector);     -- Though it has no Cflags.

      if not Stems.contains (stem_Of (Name))
      then
         Stems.insert (stem_Of (Name), Filenames.Vectors.empty_Vector);
      end if;

      Stems (stem_Of (Name)).append (Name);

      if         GNAT.OS_Lib.is_Symbolic_Link (Filename)
        and then ada.Directories.base_Name (ada.Directories.full_Name (Filename)) /= Name     -- Not vapoursynth.pc, a link to a file of its own
      then                                                                                    -- name, in the folder of its library.
         Aliases.append (Name);
      end if;
      -- That of the file which a link leads to, as pkg-config takes it: vapoursynth's
      -- /usr/lib/pkgconfig/vapoursynth.pc is a link to its own folder, which its prefix is above.
      --
      Values.include ("pcfiledir", ada.Directories.containing_Directory (if GNAT.OS_Lib.is_Symbolic_Link (Filename)
                                                                         then ada.Directories.full_Name (Filename)
                                                                         else Filename));

      declare
         Text  : constant String := text_File.load (Filename);
         First : Positive        := Text'First;
         Last  : Natural;
      begin
         while First <= Text'Last
         loop
            Last := Index (Text, [1 => LF], From => First);
            Last := (if Last = 0 then Text'Last else Last - 1);

            declare
               Comment : constant Natural := Index (Text (First .. Last), "#");
               Line    : constant String  := trim (Text (First .. (if Comment = 0 then Last else Comment - 1)), Blanks, Blanks);
               Equal   : constant Natural := Index (Line, "=");
               Colon   : constant Natural := Index (Line, ":");
            begin
               if         Equal /= 0
                 and then (Colon = 0 or else Equal < Colon)
               then
                  Values.include (trim (Line (Line'First .. Equal - 1), Blanks, Blanks),
                                  expanded (trim (Line (Equal + 1 .. Line'Last), Blanks, Blanks)));

               elsif         Colon /= 0
                    and then ada.Characters.handling.to_Lower (trim (Line (Line'First .. Colon - 1), Blanks, Blanks)) = "version"
               then
                  Versions.include (Name, expanded (trim (Line (Colon + 1 .. Line'Last), Blanks, Blanks)));

               elsif         Colon /= 0
                    and then ada.Characters.handling.to_Lower (trim (Line (Line'First .. Colon - 1), Blanks, Blanks)) = "cflags"
               then
                  own_Folders.include (Name, include_Folders (expanded (Line (Colon + 1 .. Line'Last))));

                  for Folder of own_Folders (Name)
                  loop
                     if not (for some System of system_Folders =>        System = Folder     -- Which a compiler looks in by itself,
                                                                  or else Filenames.is_Within (System, Folder => Folder))     -- or one which has
                     then                                                                                                     -- it, as guile-3.0's
                                                                                                                              -- '-I/usr'.
                        if not Packages_in.contains (Folder)
                        then
                           Packages_in.insert (Folder, Filenames.Vectors.empty_Vector);
                        end if;

                        Filenames.add (Name, To => Packages_in (Folder));
                     end if;
                  end loop;

               elsif         Colon /= 0
                    and then ada.Characters.handling.to_Lower (trim (Line (Line'First .. Colon - 1), Blanks, Blanks)) = "libs"
               then
                  for Folder of include_Folders (expanded (Line (Colon + 1 .. Line'Last)), Option => "-L")
                  loop
                     Filenames.add (Folder, To => Linked);
                  end loop;

                  declare
                     -- Its own library, the first which they name, as many name those which theirs
                     -- needs after it ('-lpthread', '-lm', '-lz'); none where that is a file, as
                     -- mkl-static-lp64-seq's '-Wl,--start-group ${libdir}/libmkl_core.a ...
                     -- -Wl,--end-group -lpthread'.
                     --
                     Libs  : constant String := expanded (Line (Colon + 1 .. Line'Last));
                     First : Positive        := Libs'First;
                     Last  : Natural;
                  begin
                     while First <= Libs'Last
                     loop
                        Last := Index (Libs, Spaces, From => First);
                        Last := (if Last = 0 then Libs'Last else Last - 1);

                        if         Last - First + 1 > 2
                          and then Libs (First .. First + 1) = "-l"
                        then
                           if not Givers.contains (Libs (First + 2 .. Last))
                           then
                              Givers.insert (Libs (First + 2 .. Last), Filenames.Vectors.empty_Vector);
                           end if;

                           Filenames.add (Name, To => Givers (Libs (First + 2 .. Last)));
                           exit;

                        elsif         Last >= First
                             and then Libs (First) /= '-'     -- An option, as '-L' or '-Wl,--start-group'.
                        then
                           exit;
                        end if;

                        First := Last + 2;
                     end loop;
                  end;
               end if;
            end;

            First := Last + 2;
         end loop;
      end;

      if (for all Folder of own_Folders (Name) => system_Folders.contains (Folder))
      then
         declare
            Key    : constant String := plain_Of (Name);
            Having :          Filenames.Vector;
         begin
            if System_Only.contains (Key)
            then
               Having := System_Only (Key);
            end if;

            Having.append (Name);
            System_Only.include (Key, Having);
         end;
      end if;

   exception
      when others =>
         null;     -- As one which can not be read has no folders.
   end read_Package;



   function search_Path return String
   --
   -- The folders of the files of the packages, as pkg-config looks in them: those of
   -- PKG_CONFIG_PATH, and then its own, which it is asked for once, each before a ':'.
   --
   is
      Status : Integer;
   begin
      if not is_Path_Told
      then
         own_Path     := to_unbounded_String (trim (asked (Arguments => ["--variable", "pc_path", "pkg-config"],
                                                           Status    => Status),
                                                    Spaces, Spaces));
         is_Path_Told := True;
      end if;

      return   (if ada.Environment_Variables.exists ("PKG_CONFIG_PATH") then ada.Environment_Variables.Value ("PKG_CONFIG_PATH") & ':'
                                                                       else "")
             & to_String (own_Path) & ':';
   end search_Path;



   function is_Folder (Name : in String) return Boolean
   is (         Name /= ""
       and then ada.Directories.exists (Name)
       and then ada.Directories."=" (ada.Directories.Kind (Name), ada.Directories.Directory));



   generic
      with procedure act (Folder : in String);
   procedure for_each_Folder (Path : in String);
   --
   -- Each of the folders of the Path which there is.

   procedure for_each_Folder (Path : in String)
   is
      First : Positive := Path'First;
      Last  : Natural;
   begin
      while First <= Path'Last
      loop
         Last := Index (Path, ":", From => First);
         Last := (if Last = 0 then Path'Last else Last - 1);

         if is_Folder (Path (First .. Last))
         then
            act (Path (First .. Last));
         end if;

         First := Last + 2;
      end loop;
   end for_each_Folder;



   function State_of (Path : in String) return String
   --
   -- Each of the folders of the Path, with the time it was last changed, as when a package is
   -- installed or removed.
   --
   is
      Result : unbounded_String;


      Start : constant ada.Calendar.Time := ada.Calendar.time_Of (2000, 1, 1);


      procedure add (Folder : in String)
      is
         use type ada.Calendar.Time;
      begin
         append (Result, Folder & Duration'Image (ada.Directories.modification_Time (Folder) - Start) & LF);     -- Finer than a second.
      end add;


      procedure add_All is new for_each_Folder (add);

   begin
      add_All (Path);
      return to_String (Result);
   end State_of;



   procedure read_Packages (Path : in String)
   --
   -- Those of the folders of the Path.
   --
   is
      procedure read (Each : in ada.Directories.Directory_Entry_Type)
      is
      begin
         read_Package (ada.Directories.full_Name (Each));
      end read;


      procedure search (Folder : in String)
      is
      begin
         ada.Directories.search (Folder, "*.pc", [ada.Directories.ordinary_File => True,
                                                  others                        => False],
                                 read'Access);
      end search;


      procedure search_All is new for_each_Folder (search);

   begin
      search_All (Path);
   end read_Packages;



   function full_Folders (Package_Name : in String) return Filenames.Vector
   --
   -- Those of the package, with those of the packages which it requires, as pkg-config gives
   -- them, once; none where it can not.
   --
   is
   begin
      if not all_Folders.contains (Package_Name)
      then
         declare
            Status : Integer;
            Cflags : constant String := asked (Arguments => ["--cflags-only-I", Package_Name],
                                               Status    => Status);
         begin
            all_Folders.insert (Package_Name, (if Status = 0 then include_Folders (Cflags)
                                                             else Filenames.Vectors.empty_Vector));
         end;
      end if;

      return all_Folders (Package_Name);
   end full_Folders;



   procedure read_All
   --
   -- The files of the packages, where they have not been read since they or their path changed.
   --
   is
      Path  : constant String := search_Path;
      State : constant String := State_of (Path);
   begin
      if        not is_Read
        or else read_State /= State
      then
         own_Folders.clear;
         all_Folders.clear;
         Packages_in.clear;
         by_Name    .clear;
         Found      .clear;
         Stems      .clear;
         Aliases    .clear;
         Versions   .clear;
         Libraries  .clear;
         Publics    .clear;
         Privates   .clear;
         Linked     .clear;
         Givers     .clear;
         System_Only.clear;
         read_Packages (Path);

         read_State := to_unbounded_String (State);
         is_Read    := True;
      end if;
   end read_All;



   function Folders_of (Name : in String;   Includer : in String) return Filenames.Vector
   is
      Key : constant String := ada.Directories.containing_Directory (Includer) & LF & Name;

      Best     : Filenames.Vector;
      has_Best : Boolean := False;


      function has_It (Folders : in Filenames.Vector) return Boolean
      is (for some Folder of Folders => Filenames.is_Readable (Folder & "/" & Name));


      procedure consider (Folders : in Filenames.Vector)
      is
      begin
         if         has_It (Folders)
           and then (not has_Best or else Folders.Length < Best.Length)
         then
            Best     := Folders;
            has_Best := True;
         end if;
      end consider;

   begin
      read_All;

      if Found.contains (Key)
      then
         return Found (Key);
      end if;

      if         Name /= ""
        and then Name (Name'First) not in '/' | '.'     -- As one from the root, or the folder of the header, is no package's.
      then
         for Each in own_Folders.iterate     -- Of the library of the Includer,
         loop
            if (for some Folder of Folder_Maps.Element (Each) =>          Filenames.is_Within (Includer, Folder)
                                                             and then not Filenames.system_Folders.contains (Folder))     -- not of many, as /usr/include.
            then
               consider (full_Folders (Folder_Maps.Key (Each)));
            end if;
         end loop;

         if not has_Best
         then
            -- Else of a package named after the folder of the system's which has the Includer, its
            -- first below it, by the name less 'lib', '-', '_', '.' and case, but with its digits,
            -- whose own folders are but the system's, as adwaita-qt's, which gives '-I/usr/include',
            -- is of /usr/include/AdwaitaQt, and requires Qt5Widgets, which requires Qt5Gui, whose
            -- folder has the <QColor> of its adwaita.h, as Qt6Gui's has too, and adwaita-qt6 is of
            -- /usr/include/AdwaitaQt6.
            --
            for System of Filenames.system_Folders
            loop
               if Filenames.is_Within (Includer, System)
               then
                  declare
                     Rest  : constant String  := Includer (Includer'First + System'Length + 1 .. Includer'Last);
                     Slash : constant Natural := Index (Rest, "/");
                  begin
                     if         Slash > Rest'First
                       and then System_Only.contains (plain_Of (Rest (Rest'First .. Slash - 1)))
                     then
                        for Each of System_Only (plain_Of (Rest (Rest'First .. Slash - 1)))
                        loop
                           consider (full_Folders (Each));
                        end loop;
                     end if;
                  end;
               end if;
            end loop;
         end if;

         if         not has_Best
           and then not by_Name.contains (Name)     -- As each folder of each package would be looked in again.
         then
            declare
               Having : Filenames.Vector;     -- The folders which have it.


               function Version_of (Folder : in String) return String
               --
               -- The latest of those of the aliases which give the folder, else "", as an alias
               -- names the default of several versions: python3.pc is a link to python-3.14.pc.
               --
               is
                  Result : unbounded_String;
               begin
                  for Package_Name of Packages_in (Folder)
                  loop
                     if         Aliases .contains (Package_Name)
                       and then Versions.contains (Package_Name)
                       and then is_Later (Versions (Package_Name), Than => to_String (Result))
                     then
                        Result := to_unbounded_String (Versions (Package_Name));
                     end if;
                  end loop;

                  return to_String (Result);
               end Version_of;


               Latest : unbounded_String;     -- Of the Having, the latest version,
               Where  : unbounded_String;     -- the folder of it,
               Count  : Natural := 0;         -- and how many are of it.

            begin
               for Each in Packages_in.iterate
               loop
                  if Filenames.is_Readable (Folder_Maps.Key (Each) & "/" & Name)
                  then
                     Having.append (Folder_Maps.Key (Each));
                  end if;
               end loop;

               for Each of Having
               loop
                  if is_Later (Version_of (Each), Than => to_String (Latest))
                  then
                     Latest := to_unbounded_String (Version_of (Each));
                  end if;
               end loop;

               for Each of Having
               loop
                  if Version_of (Each) = Latest
                  then
                     Where := to_unbounded_String (Each);
                     Count := Count + 1;
                  end if;
               end loop;

               -- Where several have it, as glib's and glib-2.0's do, it is not known which, unless
               -- one is given by an alias of a later version than any other's, as python3's is, of
               -- python-3.13's and python-3.14's, and rather than python2's, of python-2.7; and
               -- lua5.4's rather than lua5.1's.
               --
               if Count = 1
               then
                  for Package_Name of Packages_in (to_String (Where))
                  loop
                     consider (full_Folders (Package_Name));
                  end loop;

               elsif Index (Name, "/") > Name'First
               then
                  -- Else, of a Name with a folder, one given by a package named after that folder,
                  -- as eigen3's /usr/include/eigen3 of 'Eigen/Core', rather than TensorFlow's copy
                  -- of it in /usr/include/tensorflow; but not where another is of a name which
                  -- begins alike, but for digits, as gtk+-3.0's of gtk4's 'gtk/gtk.h', and Qt5Core's
                  -- of QtCore's (Qt 4).
                  --
                  declare
                     Stem  : constant String := stem_Of (Name (Name'First .. Index (Name, "/") - 1));
                     Named : unbounded_String;
                     Many  : Boolean := False;


                     function Letters (Text : in String) return String     -- The Text less its digits.
                     is
                        Result : String (1 .. Text'Length);
                        Last   : Natural := 0;
                     begin
                        for Each of Text
                        loop
                           if Each not in '0' .. '9'
                           then
                              Last          := Last + 1;
                              Result (Last) := Each;
                           end if;
                        end loop;

                        return Result (1 .. Last);
                     end Letters;


                     function is_Alike (Package_Name : in String) return Boolean
                     is
                        Its  : constant String := Letters (stem_Of (Package_Name));
                        Ours : constant String := Letters (Stem);
                     begin
                        return         Its'Length >= Ours'Length
                               and then Its (Its'First .. Its'First + Ours'Length - 1) = Ours;
                     end is_Alike;

                  begin
                     for Each of Having
                     loop
                        if (for some Package_Name of Packages_in (Each) => is_Alike (Package_Name))
                        then
                           Many  := Named /= "";
                           Named := to_unbounded_String (Each);
                        end if;
                        exit when Many;
                     end loop;

                     if         Named /= ""
                       and then not Many
                     then
                        for Package_Name of Packages_in (to_String (Named))
                        loop
                           if stem_Of (Package_Name) = Stem
                           then
                              consider (full_Folders (Package_Name));
                           end if;
                        end loop;
                     end if;
                  end;
               end if;
            end;

            by_Name.insert (Name, Best);
         end if;

         if not has_Best
         then
            Best := by_Name (Name);
         end if;
      end if;

      Found.insert (Key, Best);

      return Best;
   end Folders_of;



   function Packages_having (Filename : in String) return Filenames.Vector
   is
      Result : Filenames.Vector;
   begin
      read_All;

      for Each in Packages_in.iterate
      loop
         if Filenames.is_Within (Filename, Folder => Folder_Maps.Key (Each))
         then
            for Package_Name of Folder_Maps.Element (Each)
            loop
               Filenames.add (Package_Name, To => Result);
            end loop;
         end if;
      end loop;

      return Result;
   end Packages_having;



   function all_Packages return Filenames.Vector
   is
   begin
      read_All;

      return Result : Filenames.Vector
      do
         for Each in own_Folders.iterate
         loop
            Result.append (Folder_Maps.Key (Each));
         end loop;
      end return;
   end all_Packages;



   function own_Folders_of (Package_Name : in String) return Filenames.Vector
   is
   begin
      read_All;

      return Result : Filenames.Vector
      do
         for Each in Packages_in.iterate     -- Of the folders but those of the system, in order.
         loop
            if Folder_Maps.Element (Each).contains (Package_Name)
            then
               Result.append (Folder_Maps.Key (Each));
            end if;
         end loop;
      end return;
   end own_Folders_of;



   function packaged_Folders return Filenames.Vector
   is
   begin
      read_All;

      return Result : Filenames.Vector
      do
         for Each in Packages_in.iterate
         loop
            Result.append (Folder_Maps.Key (Each));
         end loop;
      end return;
   end packaged_Folders;



   function packaged_Libraries return Filenames.Vector
   is
   begin
      read_All;

      return Result : Filenames.Vector
      do
         for Each of Linked
         loop
            if is_Folder (Each)     -- As a file may give a folder of its build, or a relative one.
            then
               Result.append (Each);
            end if;
         end loop;
      end return;
   end packaged_Libraries;



   function is_Packaged (Name : in String) return Boolean
   is
   begin
      read_All;

      return     Name /= ""
        and then Name (Name'First) not in '/' | '.'
        and then (for some Each in Packages_in.iterate => Filenames.is_Readable (Folder_Maps.Key (Each) & "/" & Name));
   end is_Packaged;



   function Package_needed (Name : in String;   Needed : in Filenames.Vector) return String
   is
      Best          : Filenames.Vector;
      best_Package  : unbounded_String;
      has_Best      : Boolean := False;


      function plain_Of (Library : in String) return String
      --
      -- The name of the Library less 'lib' and '.so' and what follows it, as '-l' names it:
      -- 'Qt5Core' of 'libQt5Core.so.5'.
      --
      is
         Last : constant Natural := Index (Library, ".so");
      begin
         if         Library'Length > 3
           and then Library (Library'First .. Library'First + 2) = "lib"
           and then Last > Library'First + 3
         then
            return Library (Library'First + 3 .. Last - 1);
         end if;

         return "";
      end plain_Of;

   begin
      read_All;

      if        Name = ""
        or else Name (Name'First) in '/' | '.'
        or else Needed.is_Empty
      then
         return "";
      end if;

      for Each in Packages_in.iterate
      loop
         if Filenames.is_Readable (Folder_Maps.Key (Each) & "/" & Name)
         then
            for Package_Name of Folder_Maps.Element (Each)
            loop
               if (for some Library of Needed =>          Givers.contains (plain_Of (Library))
                                                 and then Givers (plain_Of (Library)).contains (Package_Name))
               then
                  declare
                     Folders : constant Filenames.Vector := full_Folders (Package_Name);
                  begin
                     if not has_Best or else Folders.Length < Best.Length
                     then
                        Best         := Folders;
                        best_Package := to_unbounded_String (Package_Name);
                        has_Best     := True;
                     end if;
                  end;
               end if;
            end loop;
         end if;
      end loop;

      return to_String (best_Package);
   end Package_needed;



   function Folders_given (Package_Name : in String) return Filenames.Vector
   is
   begin
      read_All;
      return full_Folders (Package_Name);
   end Folders_given;



   function Packages_giving (Library : in String) return Filenames.Vector
   is
   begin
      read_All;
      return (if Givers.contains (Library) then Givers (Library) else Filenames.Vectors.empty_Vector);
   end Packages_giving;



   function Packages_named (Name : in String) return Filenames.Vector
   is
      Stem : constant String := stem_Of (Name);
   begin
      read_All;

      if         Stem /= ""
        and then Stems.contains (Stem)
      then
         return Stems (Stem);
      end if;

      return Filenames.Vectors.empty_Vector;
   end Packages_named;



   function Libraries_of (Package_Name : in String) return String
   is
   begin
      read_All;

      if not Libraries.contains (Package_Name)
      then
         declare
            Status : Integer;
            Libs   : constant String := asked (Arguments => ["--libs", Package_Name],
                                               Status    => Status);
         begin
            Libraries.insert (Package_Name, (if Status = 0 then trim (Libs, Spaces, Spaces)
                                                           else ""));
         end;
      end if;

      return Libraries (Package_Name);
   end Libraries_of;



   function requirements_Asked (Package_Name : in String;
                                Option       : in String;
                                Cache        : in out Folder_Maps.Map) return Filenames.Vector
   --
   -- The packages which pkg-config gives of the package by the Option ('--print-requires'), each
   -- by the first word of its line, as a version may follow it ('x11 >= 1.6'); once, and none
   -- where pkg-config can not tell them.
   --
   is
   begin
      read_All;

      if not Cache.contains (Package_Name)
      then
         declare
            Status : Integer;
            Lines  : constant String := asked (Arguments => [Option, Package_Name],
                                               Status    => Status);
            Result : Filenames.Vector;
         begin
            if Status = 0
            then
               for Each in Lines'Range
               loop
                  if         Lines (Each) not in ' ' | HT | CR | LF
                    and then (Each = Lines'First or else Lines (Each - 1) = LF)
                  then
                     declare
                        Last : Natural := Each;
                     begin
                        while     Last < Lines'Last
                          and then Lines (Last + 1) not in ' ' | HT | CR | LF
                        loop
                           Last := Last + 1;
                        end loop;

                        Filenames.add (Lines (Each .. Last), To => Result);
                     end;
                  end if;
               end loop;
            end if;

            Cache.insert (Package_Name, Result);
         end;
      end if;

      return Cache (Package_Name);
   end requirements_Asked;



   function Requirements (Package_Name : in String) return Filenames.Vector
   is (requirements_Asked (Package_Name, "--print-requires", Publics));



   function private_Requirements (Package_Name : in String) return Filenames.Vector
   is (requirements_Asked (Package_Name, "--print-requires-private", Privates));


end swig4ada_GUI.pkg_Config;
