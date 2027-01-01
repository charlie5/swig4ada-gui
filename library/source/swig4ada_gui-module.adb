with
     swig4ada_GUI.Compiler,
     swig4ada_GUI.Generator,
     swig4ada_GUI.Syntax,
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
   -- Those which tell of the output, rather than of how the module is read, are passed over, but
   -- '-cpp-exceptions', as a module which imports it must be generated alike (swig4ada's manual, 'C++
   -- exceptions as Ada exceptions'): the packages of its classes have the exceptions which its own
   -- run gave them, and a wrapper of the other would else catch what its functions throw.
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
                 or else is_For ("-U")
                 or else is_For ("-std=")     -- As the standard decides what the headers have, as of '__cplusplus',
                 or else Argument = "-platform-macros"     -- as do the macros of the platform,
                 or else Argument = "-compiler-macros"     -- and of the compiler.
                 or else Argument = "-cpperraswarn"
                 or else Argument = "-cpp-exceptions"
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
        or else Trimmed (Trimmed'First + Directive'Length) in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_'     -- Of another word, as '%includes'.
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



   function Switched (Line : in String) return String
   is
      First : constant Natural := Index (Line, Blanks, Test => ada.Strings.Outside);     -- That of the directive.


      function switched_From (Directive : in String;   Other : in String) return String
      is
         Name : constant String := Name_in (Line, Directive);
      begin
         if Name = ""
         then
            return "";
         end if;

         declare
            Dot       : constant Natural  := Index (Name, ".", Going => ada.Strings.Backward);
            Extension : constant String   := (if Dot = 0 then "" else Name (Dot + 1 .. Name'Last));     -- A dot of a folder is followed by a '/'.
            After     : constant Positive := First + Directive'Length;
            Rest      :          Positive := After;     -- What follows the blanks after the directive.
         begin
            if Extension in "i" | "swg" | "swig"
            then
               return "";
            end if;

            while Line (Rest) in ' ' | HT
            loop
               Rest := Rest + 1;
            end loop;

            if Line (Rest) = '('
            then
               return "";
            end if;

            return   Line (Line'First .. First - 1)
                   & Other
                   & Natural'Max (1, Rest - After + Directive'Length - Other'Length) * ' '
                   & Line (Rest .. Line'Last);
         end;
      end switched_From;


      from_Include : constant String := switched_From ("%include", Other => "%import");

   begin
      return (if from_Include /= "" then from_Include
                                    else switched_From ("%import", Other => "%include"));
   end Switched;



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



   function Inclusions_in (Text : in String) return inclusion_Vectors.Vector
   is
      use type Syntax.Kind;

      Spans  : constant Syntax.Span_Vector := Syntax.Spans_of (Text);
      Result :          inclusion_Vectors.Vector;
      First  :          Positive           := Text'First;
      Number :          Positive           := 1;     -- That of the line.
   begin
      while First <= Text'Last
      loop
         declare
            Last    : constant Natural  := Index (Text, [1 => LF], From => First);
            Next    : constant Positive := (if Last = 0 then Text'Last + 1 else Last + 1);
            Line    : constant String   := Text (First .. Next - 1);
            Leading : constant Natural  := Index_Non_Blank (Line);


            procedure take (Kind : in String)
            is
            begin
               if Name_in (Line, Kind) /= ""
               then
                  Result.append (Inclusion' (Directive => to_unbounded_String (Kind),
                                             Name      => to_unbounded_String (Name_in (Line, Kind)),
                                             Line      => Number));
               end if;
            end take;

         begin
            if         Leading /= 0
              and then not (for some Each of Spans => Each.Kind in Syntax.Comment | Syntax.Code
                                                      and then Leading in Each.First .. Each.Last)
            then
               take ("%include");
               take ("%import");
            end if;

            First  := Next;
            Number := Number + 1;
         end;
      end loop;

      return Result;
   end Inclusions_in;



   function include_Name (Header : in String;   Folder  : in String;
                                                 Options : in String) return String
   is
      the_Module : Item;     -- For the folders which its options name.


      function from (the_Folder : in String) return String
      --
      -- The Header's name within the Folder, which it is within.
      --
      is (Header (Header'First + the_Folder'Length + 1 .. Header'Last));

   begin
      if is_Within (Header, Folder)     -- Which swig4ada looks in first, as the compiler does (Compiler.to_Plan).
      then
         return from (Folder);
      end if;

      read_Options (Options, Folder, the_Module);

      for Each of the_Module.Folders
      loop
         if         is_Within (Header, Each)
           and then included_File (from (Each), Folder, Options, Library => "") = Header     -- Not another of the name, in a folder looked in ahead of it.
         then
            return from (Each);
         end if;
      end loop;

      declare     -- By '../', from a folder which they share, at most two up, as a project keeps its interface files and its headers
                  -- near each other (bindings/ada and include). Farther, the folders are taken for unrelated, as /usr/include and
                  -- one of the user's, and the absolute name is kept.
         Up    : Natural := 0;
         Above : unbounded_String := to_unbounded_String (Folder);
      begin
         while Up < 2
         loop
            Up    := Up + 1;
            Above := to_unbounded_String (ada.Directories.containing_Directory (to_String (Above)));

            if is_Within (Header, to_String (Above))
            then
               return (Up * "../") & from (to_String (Above));
            end if;
         end loop;
      end;

      return Header;

   exception
      when ada.Directories.use_Error =>     -- Above the root, which has none. Nor is any name within the root, by 'is_Within'.
         return Header;
   end include_Name;



   type Layout is
      record
         block_First  : Natural := 0;     -- The code of the first block, between its '%{' and its '%}', or 0 for none.
         block_Last   : Natural := 0;

         included     : Filenames.Vector;     -- What the Text includes already, by '%include' or '%import',
         hashed       : Filenames.Vector;     -- and by '#include'.

         after_Header : Natural := 0;     -- Just past the line which includes a header last, or 0 for none,
         after_Module : Natural := 0;     -- that of the '%module',
         after_Hash   : Natural := 0;     -- and that of the last '#include' in the block,
         first_Hash   : Natural := 0;     -- and the start of the line of the first, where it begins within the block.
      end record;


   function layout_of (Text : in String) return Layout
   --
   -- Where with_Headers puts what it puts in: the first block of code which no directive but
   -- '%header' begins, and which is closed, so that what is put in stays in it.
   --
   is
      use type Syntax.Kind;

      Spans : constant Syntax.Span_Vector := Syntax.Spans_of (Text);


      function line_Start (Offset : in Positive) return Positive
      is
         Last_LF : constant Natural := Index (Text (Text'First .. Offset - 1), [1 => LF], Going => ada.Strings.Backward);
      begin
         return (if Last_LF = 0 then Text'First else Last_LF + 1);
      end line_Start;


      function line_End (From : in Positive) return Positive
      --
      -- Just past the line end after the From, or past the end of the Text where it has none.
      --
      is
         Last : constant Natural := Index (Text, [1 => LF], From => From);
      begin
         return (if Last = 0 then Text'Last + 1 else Last + 1);
      end line_End;


      function is_Of (Offset : in Positive;   Kind : in Syntax.Kind) return Boolean
      is (for some Each of Spans => Each.Kind = Kind and then Offset in Each.First .. Each.Last);


      function spells (Span : in Syntax.Span;   Word : in String) return Boolean
      is (Span.Kind = Syntax.Directive and then Text (Span.First .. Span.Last) = Word);


      Result : Layout;

   begin
      -- The block.
      --
      for Each in Spans.first_Index .. Spans.last_Index
      loop
         if         spells (Spans (Each), "%{")
           and then trim (Text (line_Start (Spans (Each).First) .. Spans (Each).First - 1), Blanks, Blanks) in "" | "%header"
         then
            for Later in Each + 1 .. Spans.last_Index
            loop
               if spells (Spans (Later), "%}")
               then
                  Result.block_First := Spans (Each).Last + 1;
                  Result.block_Last  := Spans (Later).First - 1;
                  exit;
               end if;
            end loop;

            exit;     -- As one which is not closed holds the rest of the Text.
         end if;
      end loop;

      -- The lines.
      --
      declare
         First : Positive := Text'First;
      begin
         while First <= Text'Last
         loop
            declare
               Next    : constant Positive := line_End (First);
               Line    : constant String   := Text (First .. Next - 1);
               Leading : constant Natural  := Index_Non_Blank (Line);
            begin
               if        Leading = 0
                 or else is_Of (Leading, Syntax.Comment)
               then
                  null;

               elsif is_Of (Leading, Syntax.Code)
               then
                  if Name_in (Line, "#include") /= ""
                  then
                     add (Name_in (Line, "#include"), To => Result.hashed);

                     if         Result.block_First /= 0
                       and then Leading in Result.block_First .. Result.block_Last
                       and then Next - 1 <= Result.block_Last + 1     -- Its line ends within the block.
                     then
                        Result.after_Hash := Next;

                        if         Result.first_Hash = 0
                          and then First >= Result.block_First
                        then
                           Result.first_Hash := First;
                        end if;
                     end if;
                  end if;

               else
                  if         Name_in (Line, "%module") /= ""
                    and then Result.after_Module = 0
                  then
                     Result.after_Module := Next;
                  end if;

                  if Name_in (Line, "%import") /= ""
                  then
                     add (Name_in (Line, "%import"), To => Result.included);
                  end if;

                  if Name_in (Line, "%include") /= ""
                  then
                     add (Name_in (Line, "%include"), To => Result.included);

                     if ada.Directories.Extension (Name_in (Line, "%include")) not in "i" | "swg"     -- Not a library file, as <std_string.i>.
                     then
                        Result.after_Header := Next;
                     end if;
                  end if;
               end if;

               First := Next;
            end;
         end loop;
      end;

      return Result;
   end layout_of;



   function with_Headers (Text : in String;   Names : in Filenames.Vector) return String
   is
      the_Layout    : constant Layout  := layout_of (Text);

      block_First   : constant Natural := the_Layout.block_First;
      block_Last    : constant Natural := the_Layout.block_Last;

      included      : Filenames.Vector := the_Layout.included;
      hashed        : Filenames.Vector := the_Layout.hashed;

      after_Header  : constant Natural := the_Layout.after_Header;
      after_Module  : constant Natural := the_Layout.after_Module;
      after_Hash    : constant Natural := the_Layout.after_Hash;

      Includes      : unbounded_String;     -- What is put in of the Names,
      Hashes        : unbounded_String;     -- and in the block.


      function line_End (From : in Positive) return Positive
      --
      -- Just past the line end after the From, or past the end of the Text where it has none.
      --
      is
         Last : constant Natural := Index (Text, [1 => LF], From => From);
      begin
         return (if Last = 0 then Text'Last + 1 else Last + 1);
      end line_End;

   begin
      -- What is put in.
      --
      for Each of Names
      loop
         if not included.contains (Each)
         then
            append (Includes, "%include """ & Each & '"' & LF);
            included.append (Each);
         end if;

         if not hashed.contains (Each)
         then
            append (Hashes, "#include """ & Each & '"' & LF);
            hashed.append (Each);
         end if;
      end loop;

      declare
         type Insertion is
            record
               Offset : Positive;     -- Of the character which it goes ahead of, or one past the end.
               Text   : unbounded_String;
            end record;

         function with_Break (Offset : in Positive;   Lines : in unbounded_String) return Insertion
         --
         -- The Lines, after a line end where the Offset is not at the start of a line.
         --
         is (Offset, (if Offset = Text'First or else Text (Offset - 1) = LF then Lines else LF & Lines));

         Block  : Insertion;
         Header : Insertion;
      begin
         if Hashes = ""
         then
            Block := (Text'First, null_unbounded_String);

         elsif block_First = 0
         then
            Block := with_Break ((if after_Module /= 0 then after_Module else Text'First),  to_unbounded_String ("%{" & LF) & Hashes & "%}" & LF);

         elsif after_Hash /= 0
         then
            Block := (after_Hash, Hashes);

         elsif line_End (block_First) <= block_Last + 1     -- Nothing but blanks after the '%{', on its line, which ends within the block.
           and then trim (Text (block_First .. line_End (block_First) - 2), Blanks, Blanks) = ""
         then
            Block := (line_End (block_First), Hashes);

         else
            Block := (block_First, LF & Hashes);
         end if;

         if Includes = ""
         then
            Header := (Text'Last + 1, null_unbounded_String);
         else
            Header := with_Break ((if after_Header /= 0 then after_Header     -- Else after all, as a directive must come ahead of
                                                           else Text'Last + 1),   -- the header which it acts on.
                                  Includes);
         end if;

         if         Header.Offset = Block.Offset     -- After the block, which ends its line.
           and then Header.Text /= ""
           and then Element (Header.Text, 1) = LF
         then
            Delete (Header.Text, 1, 1);
         end if;

         if Header.Offset < Block.Offset
         then
            return   Text (Text'First    .. Header.Offset - 1) & to_String (Header.Text)
                   & Text (Header.Offset .. Block.Offset  - 1) & to_String (Block.Text)
                   & Text (Block.Offset  .. Text'Last);
         else
            return   Text (Text'First    .. Block.Offset  - 1) & to_String (Block.Text)
                   & Text (Block.Offset  .. Header.Offset - 1) & to_String (Header.Text)
                   & Text (Header.Offset .. Text'Last);
         end if;
      end;
   end with_Headers;



   function code_Place (Text : in String) return Place_in_Code
   is
      the_Layout : constant Layout  := layout_of (Text);
      Lines      : constant Natural := ada.Strings.fixed.Count (Text, [1 => LF]) + (if Text'Length = 0 or else Text (Text'Last) = LF then 0 else 1);


      function line_of (Offset : in Positive) return Positive
      --
      -- That which the character at the Offset begins, or one past the last where it is past the end.
      --
      is (if Offset > Text'Last then Lines + 1
                                else ada.Strings.fixed.Count (Text (Text'First .. Offset - 1), [1 => LF]) + 1);


      function after_Line (Offset : in Positive) return Positive
      --
      -- That after the line which the Offset is on.
      --
      is
         Last : constant Natural := Index (Text, [1 => LF], From => Offset);
      begin
         return (if Last = 0 then Lines + 1 else line_of (Last + 1));
      end after_Line;

   begin
      if the_Layout.block_First = 0
      then
         declare
            Line : constant Positive := (if the_Layout.after_Module = 0 then 1 else line_of (the_Layout.after_Module));
         begin
            return (Line => Line,   in_Block => False,   Hashed => the_Layout.hashed,   first_Line => Line);
         end;

      elsif the_Layout.after_Hash /= 0
      then
         declare
            Line : constant Positive := line_of (the_Layout.after_Hash);
         begin
            return (Line       => Line,
                    in_Block   => True,
                    Hashed     => the_Layout.hashed,
                    first_Line => (if the_Layout.first_Hash = 0 then Line else line_of (the_Layout.first_Hash)));
         end;

      else
         declare
            Opening_End : constant Natural := Index (Text, [1 => LF], From => the_Layout.block_First);     -- That of the line of the '%{'.
         begin
            if         Opening_End /= 0
              and then Opening_End <= the_Layout.block_Last + 1
              and then trim (Text (the_Layout.block_First .. Opening_End - 1), Blanks, Blanks) = ""
            then
               return (Line       => line_of (Opening_End + 1),
                       in_Block   => True,
                       Hashed     => the_Layout.hashed,
                       first_Line => line_of (Opening_End + 1));
            else
               return (Line       => after_Line (the_Layout.block_Last + 1),
                       in_Block   => False,
                       Hashed     => the_Layout.hashed,
                       first_Line => after_Line (the_Layout.block_Last + 1));
            end if;
         end;
      end if;
   end code_Place;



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
      Reached  :          Filenames.Vector;     -- The headers which have been included or imported.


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

            else
               if not Reached.contains (Found)
               then
                  Reached.append (Found);

                  if not (is_Import or is_Imported)
                  then
                     Result.Own.append (Found);
                  end if;
               end if;

               if is_Import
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



   function own_Headers (Filename : in String;   Options : in String;
                                                  Text    : in String) return Filenames.Vector
   is (module_of (Filename, Options, the_Text  => Text,
                                     has_Text  => True,
                                     find_Kind => False).Own);



   function is_Interface (Name : in String) return Boolean
   is
      Extension : constant String := ada.Directories.Extension (Name);
   begin
      return Extension in "i" | "swg" | "swig";
   end is_Interface;



   function option_Macros (Options : in String) return Header.Known_Macros
   is
      use GNAT.OS_Lib;

      the_Arguments : Argument_List         := Generator.to_Arguments (Options);
      Result        : Header.Known_Macros   := (is_Whole => True, others => <>);
      of_Platform   : Boolean               := False;     -- Whether swig4ada is to define its macros of the platform,
      of_Compiler   : Boolean               := False;     -- and of the compiler too,
      is_CPP        : Boolean               := False;     -- in a module of C++,
      Exceptions    : Boolean               := False;     -- with '-cpp-exceptions', as swig4ada then defines the macros of more headers of the C++ library,
      the_Standard  : unbounded_String;                   -- under the standard which '-std=c++20' names 'c++20', if any,
      Given         : Header.Definition_Map;              -- and the definition of each '-D', as swig4ada makes it ('X 1' of '-DX'),
      Taken         : Header.Name_Set;                    -- and the names which a '-U' takes away, where no '-D' after it gives them again.
   begin
      for Each of the_Arguments
      loop
         declare
            Argument : String renames Each.all;


            function after (Prefix : in String) return String
            is (if         Argument'Length > Prefix'Length
                  and then Head (Argument, Prefix'Length) = Prefix
                then Argument (Argument'First + Prefix'Length .. Argument'Last)
                else "");

            Defined   : constant String  := after ("-D");
            Equals    : constant Natural := Index (Defined, "=");
            Undefined : constant String  := after ("-U");
         begin
            if Defined /= ""
            then
               declare
                  Name  : constant String := (if Equals = 0 then Defined else Defined (Defined'First .. Equals - 1));
                  Value : constant String := (if Equals = 0 then "1"     else Defined (Equals + 1 .. Defined'Last));
               begin
                  Result.Names.include (Name);
                  Given       .include (Name, (if Value = "" then Name else Name & ' ' & Value));
                  Taken       .exclude (Name);     -- As the later of a '-D' and a '-U' of a name holds, as in gcc.
               end;

            -- As swig4ada takes away by it a macro of its own tables too since fb7e21e0, as
            -- '__SSE2__' of '-compiler-macros', and one which it defines at an '#include' of the
            -- C++ library, but not those which it defines whatever the options ('SWIG',
            -- '__cplusplus'), which is_Own tells of.
            --
            elsif Undefined /= ""
            then
               Result.Names.exclude (Undefined);
               Given       .exclude (Undefined);
               Taken       .include (Undefined);

            elsif Argument = "-platform-macros"
            then
               of_Platform := True;

            elsif Argument = "-compiler-macros"
            then
               of_Compiler := True;

            elsif Argument = "-c++"
            then
               is_CPP := True;

            elsif Argument = "-cpp-exceptions"
            then
               Exceptions := True;

            elsif         after ("-I") /= ""
                 and then after ("-I") (after ("-I")'First) = '/'     -- As one which is relative is of the folder of the interface file, which is not known here.
            then
               Result.Folders.include (after ("-I"));

            elsif after ("-std=c++") /= ""
            then
               the_Standard       := to_unbounded_String (after ("-std="));
               Result.CPP_Version := (if    after ("-std=c++") in "98" | "03" then 199711
                                      elsif after ("-std=c++") = "11"         then 201103
                                      elsif after ("-std=c++") = "14"         then 201402
                                      elsif after ("-std=c++") = "17"         then 201703
                                      elsif after ("-std=c++") = "20"         then 202002
                                      else                                         202302);

            elsif after ("-std=c") /= ""
            then
               the_Standard     := to_unbounded_String (after ("-std="));
               Result.C_Version := (if    after ("-std=c") in "89" | "90" then 0
                                    elsif after ("-std=c") = "95"         then 199409
                                    elsif after ("-std=c") = "99"         then 199901
                                    elsif after ("-std=c") = "11"         then 201112
                                    elsif after ("-std=c") in "17" | "18" then 201710
                                    else                                       202311);
            end if;
         end;
      end loop;

      for Each of the_Arguments
      loop
         free (Each);
      end loop;

      if of_Platform or else of_Compiler
      then
         declare
            Standard : constant String                := (if is_CPP = (Head (to_String (the_Standard), 3) = "c++") then to_String (the_Standard) else "");     -- Where it is of the language.
            Platform : constant Header.Definition_Map := (if of_Compiler then Compiler.swig_compiler_Macros (is_CPP, Standard, Exceptions)
                                                                         else Compiler.swig_platform_Macros (is_CPP, Standard));
         begin
            for Each in Platform.iterate
            loop
               declare
                  Name : constant String := Header.Definition_Maps.Key (Each);
               begin
                  if not Taken.contains (Name)     -- As a '-U' takes it away.
                  then
                     Result.Predefined.include (Name, (if Given.contains (Name) then Given (Name)     -- As a '-D' takes the place of one ('-D__GNUC__=16'),
                                                                                else Header.Definition_Maps.Element (Each)));
                     Result.Names     .include (Name);     -- As it is among those which may be defined ahead.
                  end if;
               end;
            end loop;
         end;
      end if;

      if of_Compiler and then is_CPP
      then
         Result.Library := Compiler.library_Macros'Access;     -- As swig4ada defines the macros of the C++ library at an '#include' of one of its headers.
      end if;

      Result.Queries    := Compiler.query_Answers'Access;     -- As swig4ada answers the operators by which a header asks the compiler what it has.
      Result.Taken_away := Taken;

      return Result;
   end option_Macros;



   function under_Standard (Ahead  : in Header.Known_Macros;
                            Before : in Header.Known_Macros;
                            After  : in Header.Known_Macros;
                            is_CPP : in Boolean) return Header.Known_Macros
   is
      Result : Header.Known_Macros := Ahead;
   begin
      if is_CPP
      then   Result.CPP_Version := After.CPP_Version;
      else   Result.C_Version   := After.C_Version;
      end if;

      for Each in Before.Predefined.iterate
      loop
         declare
            Name : constant String := Header.Definition_Maps.Key (Each);
         begin
            if not After.Predefined.contains (Name)     -- As '__GNUC_GNU_INLINE__' of C90.
            then
               Result.Predefined.exclude (Name);

               if not After.Names.contains (Name)
               then
                  Result.Names.exclude (Name);
               end if;
            end if;
         end;
      end loop;

      for Each in After.Predefined.iterate
      loop
         declare
            Name : constant String := Header.Definition_Maps.Key (Each);
         begin
            if        not Before.Predefined.contains (Name)
              or else Before.Predefined (Name) /= Header.Definition_Maps.Element (Each)
            then
               Result.Predefined.include (Name, Header.Definition_Maps.Element (Each));
               Result.Names     .include (Name);
            end if;
         end;
      end loop;

      return Result;
   end under_Standard;



   function Standards_of (is_CPP : in Boolean) return Standards
   is (if is_CPP then [(199711, "98"), (201103, "11"), (201402, "14"), (201703, "17"), (202002, "20"), (202302, "23")]
                 else [(0,      "90"), (199901, "99"), (201112, "11"), (201710, "17"), (202311, "23")]);



   function Option_of (the_Standard : in Standard;   is_CPP : in Boolean) return String
   is ((if is_CPP then "-std=c++" else "-std=c") & the_Standard.Name);



   function define_Line (Definition : in String;
                         Among      : in Header.Definition_Map := Header.Definition_Maps.empty_Map) return String
   is
      Name_Last : Natural := Definition'First - 1;


      function has_Parameters (Named : in String) return Boolean     -- Whether the Named is a macro with parameters, Among the definitions.
      is
      begin
         if not Among.contains (Named)
         then
            return False;
         end if;

         declare
            Other : constant String := Among (Named);
         begin
            return         Other'Length > Named'Length
                   and then Other (Other'First + Named'Length) = '(';
         end;
      end has_Parameters;


      function pastes (Named : in String;   Depth : in Natural := 0) return Boolean
      --
      -- Whether the body of the macro Named, Among the definitions, has a '##', or begins with a
      -- call of a macro whose body does, and so on, as boost's 'BOOST_PP_CAT(a,b) BOOST_PP_CAT_I(a, b)'.
      --
      is
         Other : constant String := Among (Named);
         First : Natural         := Index (Other, ")");
         Last  : Natural;
      begin
         if Index (Other, "##") /= 0
         then
            return True;
         end if;

         if First = 0 or else Depth = 8
         then
            return False;
         end if;

         First := First + 1;

         while First <= Other'Last and then Other (First) in ' ' | HT
         loop
            First := First + 1;
         end loop;

         Last := First - 1;

         while Last < Other'Last and then Header.is_Word (Other (Last + 1))
         loop
            Last := Last + 1;
         end loop;

         return         Last >= First
                and then has_Parameters (Other (First .. Last))
                and then pastes (Other (First .. Last), Depth + 1);
      end pastes;


      function comes_to_Function (Text : in String;   Depth : in Natural := 0) return Boolean
      --
      -- Whether the body Text is but the name of a macro with parameters, Among the definitions,
      -- or a call of one which pastes, which may come to such a name, as boost's 'BOOST_PP_CAT
      -- (BOOST_PP_REPEAT_FROM_TO_, ...)', or the name of a macro whose body is such, and so on
      -- ('BOOST_PP_LIST_FOLD_LEFT_2ND BOOST_PP_LIST_FOLD_LEFT').
      --
      is
         Name_Ended : Natural := Text'First - 1;
         Depth_of   : Natural := 0;     -- Of the parentheses of a call.
      begin
         if has_Parameters (Text)
         then
            return True;
         end if;

         if Among.contains (Text)
         then
            declare
               Other : constant String  := Among (Text);
               Blank : constant Natural := Index (Other, " ");
            begin
               return         Blank /= 0
                      and then Depth < 8
                      and then comes_to_Function (trim (Other (Blank + 1 .. Other'Last), Blanks, Blanks), Depth + 1);
            end;
         end if;

         while Name_Ended < Text'Last and then Header.is_Word (Text (Name_Ended + 1))
         loop
            Name_Ended := Name_Ended + 1;
         end loop;

         if         not has_Parameters (Text (Text'First .. Name_Ended))
           or else not pastes         (Text (Text'First .. Name_Ended))     -- As else it may be a value ('_UC_DEALLOC (f, 1)').
         then
            return False;
         end if;

         declare
            Open : Natural := Name_Ended + 1;
         begin
            while Open <= Text'Last and then Text (Open) in ' ' | HT
            loop
               Open := Open + 1;
            end loop;

            if Open > Text'Last or else Text (Open) /= '('
            then
               return False;
            end if;

            for Each in Open .. Text'Last     -- Its ')' ends the body.
            loop
               if Text (Each) = '('
               then
                  Depth_of := Depth_of + 1;

               elsif Text (Each) = ')'
               then
                  Depth_of := Depth_of - 1;

                  if Depth_of = 0
                  then
                     return Each = Text'Last;
                  end if;
               end if;
            end loop;

            return False;
         end;
      end comes_to_Function;

   begin
      while         Name_Last < Definition'Last
           and then Definition (Name_Last + 1) not in ' ' | HT | '('
      loop
         Name_Last := Name_Last + 1;
      end loop;

      if        Name_Last = Definition'Last                                                       -- No body,
        or else Definition (Name_Last + 1) = '('                                                  -- or parameters,
        or else trim (Definition (Name_Last + 1 .. Definition'Last), Blanks, Blanks) = ""
        or else Index (Definition, [1 => LF]) /= 0                                                -- or more than a line.
        or else Index (Definition, "\") /= 0
        or else comes_to_Function (trim (Definition (Name_Last + 1 .. Definition'Last), Blanks, Blanks))
      then
         return "#define " & Definition;
      end if;

      return "%define " & Definition & " %enddef";
   end define_Line;



   function with_Standard (Options : in String;   Option : in String) return String
   is
      Prefix  : constant String := "-std=";

      Result  : unbounded_String;
      Pending : unbounded_String;     -- The blanks after the last word.
      is_Put  : Boolean  := False;
      First   : Positive := Options'First;
      Last    : Natural;
   begin
      while First <= Options'Last
      loop
         Last := First;

         if Options (First) in ' ' | HT
         then
            append (Pending, Options (First));
         else
            while         Last < Options'Last
              and then Options (Last + 1) not in ' ' | HT
            loop
               Last := Last + 1;
            end loop;

            if Head (Options (First .. Last), Prefix'Length) /= Prefix
            then
               append (Result, Pending & Options (First .. Last));

            elsif not is_Put
            then
               append (Result, Pending & Option);
               is_Put := True;
            end if;     -- Else it is left out, with the blanks before it.

            Pending := null_unbounded_String;
         end if;

         First := Last + 1;
      end loop;

      if is_Put
      then
         return to_String (Result & Pending);

      elsif Result = ""
      then
         return Option;
      end if;

      return to_String (Result) & " " & Option;
   end with_Standard;



   function with_Platform (Options : in String) return String
   is
      use
           GNAT.OS_Lib,
           ada.Strings;

      Option    : constant String := "-platform-macros";
      the_Words : Argument_List   := Generator.to_Arguments (Options);
      is_Given  : Boolean         := False;
   begin
      for Each of the_Words
      loop
         is_Given := is_Given or else Each.all in Option | "-compiler-macros";     -- Which defines those of the platform too.
         free (Each);
      end loop;

      return (if    is_Given                        then Options
              elsif trim (Options, Both) = ""      then Option
              else                                      trim (Options, Right) & " " & Option);
   end with_Platform;



   function has_Switch (Options : in String;   Switch : in String) return Boolean
   is
      use GNAT.OS_Lib;

      the_Words : Argument_List := Generator.to_Arguments (Options);
      is_Given  : Boolean       := False;
   begin
      for Each of the_Words
      loop
         is_Given := is_Given or else Each.all = Switch;
         free (Each);
      end loop;

      return is_Given;
   end has_Switch;



   function with_Switch (Options : in String;   Switch : in String;
                                                On     : in Boolean) return String
   is
      use ada.Strings;
   begin
      if On
      then
         return (if    has_Switch (Options, Switch) then Options
                 elsif trim (Options, Both) = ""    then Switch
                 else                                    trim (Options, Right) & " " & Switch);
      end if;

      declare
         type Word is
            record
               First     : Positive;     -- Of its text, with its quotes,
               Last      : Natural;
               is_Switch : Boolean;
            end record;

         no_Quote : constant Character := ' ';

         Words    : array (1 .. Options'Length) of Word;
         Count    : Natural                            := 0;
         Removed  : array (Options'Range) of Boolean   := [others => False];
         at_End   : Boolean                            := False;     -- The last word is removed.
         Result   : unbounded_String;

         Value    : unbounded_String;     -- That of the word read, as Generator.to_Arguments reads it.
         Within   : Boolean   := False;
         Quote    : Character := no_Quote;
         Escaped  : Boolean   := False;
         First    : Positive  := Options'First;


         procedure begin_Word (Here : in Positive)
         is
         begin
            if not Within
            then
               First  := Here;
               Within := True;
            end if;
         end begin_Word;


         procedure end_Word (Last : in Natural)
         is
         begin
            if Within
            then
               Count         := Count + 1;
               Words (Count) := (First, Last, is_Switch => to_String (Value) = Switch);
               Value         := null_unbounded_String;
               Within        := False;
            end if;
         end end_Word;

      begin
         for Here in Options'Range
         loop
            declare
               Each : Character renames Options (Here);
            begin
               if Escaped
               then
                  append (Value, Each);
                  Escaped := False;

               elsif         Each   = '\'
                    and then Quote /= '''
               then
                  Escaped := True;
                  begin_Word (Here);

               elsif Quote /= no_Quote
               then
                  if Each = Quote
                  then   Quote := no_Quote;
                  else   append (Value, Each);
                  end if;

               elsif        Each = '"'
                    or else Each = '''
               then
                  Quote := Each;
                  begin_Word (Here);

               elsif Each = ' '
               then
                  end_Word (Here - 1);

               else
                  append (Value, Each);
                  begin_Word (Here);
               end if;
            end;
         end loop;

         end_Word (Options'Last);

         for Each in 1 .. Count
         loop
            if Words (Each).is_Switch
            then
               if Each < Count
               then
                  Removed (Words (Each).First .. Words (Each + 1).First - 1) := [others => True];     -- With the blanks after it,
               else
                  Removed ((if Each = 1 then Options'First else Words (Each - 1).Last + 1) .. Options'Last) := [others => True];     -- or ahead of it.
                  at_End := True;
               end if;
            end if;
         end loop;

         for Each in Options'Range
         loop
            if not Removed (Each)
            then
               append (Result, Options (Each));
            end if;
         end loop;

         return (if at_End then trim (to_String (Result), Right)
                           else       to_String (Result));
      end;
   end with_Switch;



   function Comments_of (Options : in String) return Comments
   is (if    has_Switch (Options, "-comments") then all_Comments
       elsif has_Switch (Options, "-doxygen")  then doxygen_Comments
       else                                         no_Comments);



   function with_Comments (Options : in String;   Kind : in Comments) return String
   is (with_Switch (with_Switch (Options, "-doxygen",  On => Kind = doxygen_Comments),
                                          "-comments", On => Kind = all_Comments));



   function with_Definition (Options : in String;   Option : in String) return String
   is
      use
           GNAT.OS_Lib,
           ada.Strings;

      function Name_of (Definition : in String) return String
      --
      -- That of the macro which the Definition ('NAME=BODY', or 'NAME') defines.
      --
      is
         Equals : constant Natural := ada.Strings.fixed.Index (Definition, "=");
      begin
         return (if Equals = 0 then Definition else Definition (Definition'First .. Equals - 1));
      end Name_of;

      Name      : constant String := Name_of (Option (Option'First + 2 .. Option'Last));
      the_Words : Argument_List   := Generator.to_Arguments (Options);
      is_Given  : Boolean         := False;
   begin
      for Each in the_Words'Range
      loop
         declare
            Word : String renames the_Words (Each).all;
         begin
            if Word'Length > 2 and then Word (Word'First .. Word'First + 1) = "-D"
            then
               is_Given := is_Given or else Name_of (Word (Word'First + 2 .. Word'Last)) = Name;

            elsif Word = "-D" and then Each < the_Words'Last
            then
               is_Given := is_Given or else Name_of (the_Words (Each + 1).all) = Name;
            end if;
         end;
      end loop;

      for Each of the_Words
      loop
         free (Each);
      end loop;

      return (if    is_Given                        then Options
              elsif trim (Options, Both) = ""      then Option
              else                                      trim (Options, Right) & " " & Option);
   end with_Definition;



   function with_Folder (Options : in String;   Folder : in String) return String
   is
      use
           GNAT.OS_Lib,
           ada.Strings;

      Option    : constant String := "-I" & Folder;
      the_Words : Argument_List   := Generator.to_Arguments (Options);
      is_Given  : Boolean         := False;
   begin
      for Each in the_Words'Range
      loop
         is_Given :=         is_Given
                     or else the_Words (Each).all = Option
                     or else (         the_Words (Each).all = "-I"
                              and then Each < the_Words'Last
                              and then the_Words (Each + 1).all = Folder);
      end loop;

      for Each of the_Words
      loop
         free (Each);
      end loop;

      return (if    is_Given                        then Options
              elsif trim (Options, Both) = ""      then Option
              else                                      trim (Options, Right) & " " & Option);
   end with_Folder;



   generic
      with function Names_in (File : in String) return Header.Name_Set;
   procedure add_Macros (Text    : in     String;
                         Line    : in     Positive;
                         Target  : in     String;
                         Folder  : in     String;
                         Options : in     String;
                         Library : in     String;
                         Read    : in out Filenames.Vector;
                         Result  : in out Header.Known_Macros;
                         Found   :    out Boolean);
   --
   -- Adds to the Result those which the Text of an interface file defines ahead of its Line,
   -- and those of the files which it includes ahead of that, else, where the Target is not "",
   -- ahead of the first inclusion of the Target, by the Text or by the interface files which it
   -- includes, which is Found or not. The interface files Read so far are not read again.



   procedure add_Macros (Text    : in     String;
                         Line    : in     Positive;
                         Target  : in     String;
                         Folder  : in     String;
                         Options : in     String;
                         Library : in     String;
                         Read    : in out Filenames.Vector;
                         Result  : in out Header.Known_Macros;
                         Found   :    out Boolean)
   is
      Last : Positive := Line;     -- The line ahead of which they are.
   begin
      Found := False;

      for Each of Inclusions_in (Text)
      loop
         exit when Each.Line >= Last;

         declare
            Included : constant String := included_File (to_String (Each.Name), Folder, Options, Library);
         begin
            if Included = ""
            then
               Result.is_Whole := False;

            elsif         Target   /= ""
              and then Included = Target
            then
               Found := True;

            elsif not is_Interface (Included)
            then
               Result.Names.union (Names_in (Included));

            elsif not Read.contains (Included)
            then
               Read.append (Included);
               add_Macros (text_File.load (Included), Positive'Last, Target, Folder, Options, Library, Read, Result, Found);
            end if;

            if Found
            then
               Last := Each.Line;
               exit;
            end if;
         end;
      end loop;

      declare
         Ahead : Natural := Text'First - 1;     -- The end of the Text ahead of the Last line.
      begin
         for Each in 2 .. Last
         loop
            Ahead := Index (Text (Ahead + 1 .. Text'Last), [1 => LF]);

            if Ahead = 0
            then
               Ahead := Text'Last;
               exit;
            end if;
         end loop;

         Result.Names.union (Header.defined_Names (Text (Text'First .. Ahead)));

         for Each of Header.undefined_Names (Text (Text'First .. Ahead))     -- As a draft's '#undef SWIG', where a header stops swig4ada at an '#error' of it.
         loop
            if Header.is_Own (Each)
            then
               Result.Undefined.include (Each);
            end if;
         end loop;
      end;
   end add_Macros;



   function Macros_ahead (Text    : in String;
                          Line    : in Positive;
                          Folder  : in String;
                          Options : in String;
                          Library : in String) return Header.Known_Macros
   is
      procedure add is new add_Macros (Names_in);

      Read   : Filenames.Vector;     -- The interface files read so far, so that none is read twice.
      Result : Header.Known_Macros := option_Macros (Options);
      Unused : Boolean;
   begin
      add (Text, Line, Target => "", Folder => Folder, Options => Options, Library => Library, Read => Read, Result => Result, Found => Unused);
      return Result;
   end Macros_ahead;



   procedure Macros_before (Text    : in     String;
                            File    : in     String;
                            Folder  : in     String;
                            Options : in     String;
                            Library : in     String;
                            Found   :    out Boolean;
                            Result  :    out Header.Known_Macros)
   is
      procedure add is new add_Macros (Names_in);

      Read : Filenames.Vector;
   begin
      Result := option_Macros (Options);
      add (Text, Positive'Last, Target => File, Folder => Folder, Options => Options, Library => Library, Read => Read, Result => Result, Found => Found);
      Result := Header.at_Home (Result, File);     -- As swig4ada looks for the file which '__has_include' asks of beside the header.
   end Macros_before;



   procedure for_each_Header (Text    : in String;
                              Folder  : in String;
                              Options : in String;
                              Library : in String)
   is
      Read    : Filenames.Vector;     -- The interface files read so far, so that none is read twice,
      Reached : Filenames.Vector;     -- and the headers taken.
      Result  : Header.Known_Macros := option_Macros (Options);


      procedure walk (Text : in String)
      is
         Done   : Natural  := Text'First - 1;     -- The end of the Text whose macros are in the Result,
         Number : Positive := 1;                  -- and the line after it.


         procedure add_ahead (Line : in Positive)
         --
         -- Adds the macros which the Text defines ahead of the Line, from those added so far.
         --
         is
            Last : Natural := Done;
         begin
            while Number < Line and then Last < Text'Last
            loop
               Last   := Index (Text (Last + 1 .. Text'Last), [1 => LF]);
               Last   := (if Last = 0 then Text'Last else Last);
               Number := Number + 1;
            end loop;

            Result.Names.union (Header.defined_Names (Text (Done + 1 .. Last)));
            Done := Last;
         end add_ahead;

      begin
         for Each of Inclusions_in (Text)
         loop
            add_ahead (Each.Line);

            declare
               Included : constant String := included_File (to_String (Each.Name), Folder, Options, Library);
            begin
               if Included = ""
               then
                  Result.is_Whole := False;

               elsif not is_Interface (Included)
               then
                  if not Reached.contains (Included)
                  then
                     Reached.append (Included);
                     take (Included, Ahead => Header.at_Home (Result, Included));
                  end if;

                  Result.Names.union (Names_in (Included));

               elsif not Read.contains (Included)
               then
                  Read.append (Included);
                  walk (text_File.load (Included));
               end if;
            end;
         end loop;

         add_ahead (Positive'Last);     -- As of an interface file which is included, ahead of the next header of the one which includes it.
      end walk;

   begin
      walk (Text);
   end for_each_Header;


end swig4ada_GUI.Module;
