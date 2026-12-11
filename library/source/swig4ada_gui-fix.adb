with
     swig4ada_GUI.Message,
     swig4ada_GUI.Module,
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Directories,
     ada.Strings.fixed,
     ada.Strings.maps;


package body swig4ada_GUI.Fix
is
   use
        swig4ada_GUI.Filenames,

        ada.Characters.latin_1,
        ada.Strings.fixed,
        ada.Strings.unbounded;


   Blanks : constant ada.Strings.maps.Character_set := ada.Strings.maps.to_Set (' ' & HT & CR);


   function begins_with (Text : in String;   Start : in String) return Boolean
   is (        Text'Length                >= Start'Length
       and then Head (Text, Start'Length)  = Start);



   ------------
   --- Messages
   --

   function Quoted (Message : in String;   Before : in String;
                                           After  : in String := "") return String
   --
   -- The name which the Message has within '', between the two texts, or "" when it has none.
   --
   is
      Start : constant Natural := Index (Message, Before & " '");
   begin
      if Start = 0
      then
         return "";
      end if;

      declare
         First : constant Positive := Start + Before'Length + 2;
         Last  : constant Natural  := (if First > Message'Last then 0 else Index (Message, "'", From => First) - 1);
      begin
         if         Last >= First
           and then begins_with (Message (Last + 2 .. Message'Last), After)
         then
            return Message (First .. Last);
         end if;

         return "";
      end;
   end Quoted;



   function Names_in (Text : in String) return Header.Name_Set
   --
   -- The names of types which a declaration uses, each with its namespaces. A name which follows
   -- 'struct', or the like, needs no declaration, and the value of a parameter is passed over.
   --
   is
      known_Names : constant Header.Name_Set := ["bool",      "char",      "class",    "const",     "double",   "extern",
                                                 "float",     "int",       "long",     "namespace", "short",    "signed",
                                                 "struct",    "typedef",   "typename", "union",     "unsigned", "using",
                                                 "void",      "volatile",
                                                 "int8_t",    "int16_t",   "int32_t",  "int64_t",   "intptr_t", "ptrdiff_t",
                                                 "uint8_t",   "uint16_t",  "uint32_t", "uint64_t",  "size_t",   "uintptr_t"];
      Result   : Header.Name_Set;
      Cursor   : Positive := Text'First;
      Last     : Positive;
      is_Tag   : Boolean  := False;     -- The next name is that of a structure, or the like.
      is_Value : Boolean  := False;
   begin
      while Cursor <= Text'Last
      loop
         Last := Cursor;

         if Header.is_Word (Text (Cursor))
         then
            while         Last < Text'Last
                 and then (        Header.is_Word (Text (Last + 1))
                           or else begins_with (Text (Last + 1 .. Text'Last), "::")
                           or else (Text (Last) = ':' and then Text (Last + 1) = ':'))
            loop
               Last := Last + 1;
            end loop;

            declare
               Name : String renames Text (Cursor .. Last);
            begin
               if         Name (Name'First) not in '0' .. '9'
                 and then not is_Value
                 and then not known_Names.contains (Name)
                 and then not is_Tag
               then
                  Result.include (Name);
               end if;

               is_Tag := Name in "struct" | "class" | "union" | "namespace";
            end;

         elsif Text (Cursor) = '='
         then
            is_Value := not begins_with (Text, "using");

         elsif Text (Cursor) = ','
         then
            is_Value := False;
         end if;

         Cursor := Last + 1;
      end loop;

      return Result;
   end Names_in;



   function plain_Name (the_Type : in String) return String
   --
   -- That of the type which a pointer, a reference or an array is made of, or "" when it has no
   -- name which can be declared, as the instance of a template has not.
   --
   is
      Result : unbounded_String;
      First  : Positive := the_Type'First;
   begin
      for Each in the_Type'Range
      loop
         if the_Type (Each) in ' ' | '*' | '&' | '[' | ']'
         then
            First := Each + 1;

         elsif not (Header.is_Word (the_Type (Each)) or else the_Type (Each) = ':')
         then
            return "";

         elsif        Each = the_Type'Last
              or else the_Type (Each + 1) in ' ' | '*' | '&' | '[' | ']'
         then
            declare
               Word : String renames the_Type (First .. Each);
            begin
               if         Word not in "const" | "volatile" | "struct" | "union" | "class" | "enum"
                 and then Word (First) not in '0' .. '9'
               then
                  if Result /= ""
                  then
                     return "";     -- As 'unsigned int'.
                  end if;

                  Result := to_unbounded_String (Word);
               end if;
            end;
         end if;
      end loop;

      return to_String (Result);
   end plain_Name;



   function unknown_Type (Message : in String) return String
   --
   -- The name of the type which the Message says is not known, or "" when it names none.
   --
   is
      type Phrase is (Plain, Parameter, a_Result, Variable, a_Pointer, an_Array);

      function found (Each : in Phrase) return String
      is (case Each
          is
             when Plain     => Quoted (Message, "Unable to bind the type",         After => ", which is not known"),
             when Parameter => Quoted (Message, ", as the type",                   After => " of its parameter "),
             when a_Result  => Quoted (Message, ", as its result type",            After => " is not known"),
             when Variable  => Quoted (Message, ", as its type",                   After => " is not known"),
             when a_Pointer => Quoted (Message, "Unable to bind the pointer type", After => ", as the type it points to is not known"),
             when an_Array  => Quoted (Message, "Unable to bind the array type",   After => ", as its element type is not known"));
   begin
      if Index (Message, " is not defined ") /= 0     -- The type is known, but not its size.
      then
         return "";
      end if;

      for Each in Phrase
      loop
         if found (Each) /= ""
         then
            return plain_Name (found (Each));
         end if;
      end loop;

      return "";
   end unknown_Type;



   -----------
   --- Context
   --

   procedure read_Messages (Messages : in String;   Context : in out Fix.Context)
   is
      First : Positive := Messages'First;
      Last  : Natural;
   begin
      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);

         if Last = 0
         then
            Last := Messages'Last + 1;
         end if;

         declare
            Line : String renames Messages (First .. Last - 1);
            Name : constant String := unknown_Type (Line);
            File : constant String := (if Name = "FILE"     -- The messages do not tell of its library file.
                                       then "%include <file.i>"
                                       else Quoted (Line, "which is not known.", After => " declares it"));
         begin
            if Name /= ""
            then
               add (Name, To => Context.unknown_Types);

               if begins_with (File, "%include ")
               then
                  Context.library_Files.include (Name, File);
               end if;
            end if;
         end;

         First := Last + 1;
      end loop;
   end read_Messages;



   function found_File (Name : in String;   Folder  : in String;
                                            Folders : in Filenames.Vector) return String
   --
   -- The absolute name of a file which is included from one in the Folder, or "".
   --
   is
      use type Filenames.Vector;

      all_Folders : constant Filenames.Vector := Folder & Folders & system_Folders;
   begin
      for Each of all_Folders
      loop
         if is_Readable (absolute (Name, Each))
         then
            return absolute (Name, Each);
         end if;
      end loop;

      return "";
   end found_File;



   procedure read_Headers (the_Module : in Module.item;   Context : in out Fix.Context)
   --
   -- Those of the interface file, and then all which they include, the nearest first.
   --
   is
      use type Filenames.Vector;

      the_Headers : Filenames.Vector := the_Module.Bound & the_Module.Known;
      Cursor      : Positive         := 1;


      procedure add_Type (the_Type : in Declaration.Item)
      is
         Name   : constant String  := to_String (the_Type.Name);
         Colons :          Natural := Index (Name, "::");


         function is_Typedef (the_Type : in Declaration.Item) return Boolean
         is (        Index (the_Type.Text, "typedef ") /= 0
             or else Index (the_Type.Text, "using ")   /= 0);

      begin
         if Context.full_Names.contains (Name)
         then
            declare
               Other : constant Declaration.Item := Context.Types (Context.full_Names (Name));
            begin
               if         Other.Text /= the_Type.Text
                 and then is_Typedef (Other)
                 and then is_Typedef (the_Type)
               then
                  Context.unsure_Types.include (Name);
               end if;
            end;

         else
            Context.Types     .append (the_Type);
            Context.full_Names.insert (Name, Context.Types.last_Index);

            while Colons /= 0
            loop
               if not Context.short_Names.contains (Name (Colons + 2 .. Name'Last))
               then
                  Context.short_Names.insert (Name (Colons + 2 .. Name'Last), Context.Types.last_Index);
               end if;

               Colons := Index (Name, "::", From => Colons + 2);
            end loop;
         end if;
      end add_Type;

   begin
      while Cursor <= the_Headers.last_Index
      loop
         declare
            Filename   : constant String      := the_Headers (Cursor);
            Text       : constant String      := text_File.load (Filename);
            the_Header : constant Header.item := Header.to_Header (Text);
         begin
            for Each of Declaration.Types (Text)
            loop
               add_Type (Each);

               if the_Module.Imported.contains (Filename)
               then
                  Context.module_Types.include (to_String (Each.Name));
               end if;
            end loop;

            Context.Macros.union (the_Header.Macros);

            for Each of the_Header.Includes
            loop
               declare
                  Found : constant String := found_File (to_String (Each.Name),
                                                         Folder  => ada.Directories.containing_Directory (Filename),
                                                         Folders => Context.Folders);
               begin
                  if Found /= ""
                  then
                     add (Found, To => the_Headers);
                  end if;
               end;
            end loop;
         end;

         Cursor := Cursor + 1;
      end loop;
   end read_Headers;



   function to_Context (Filename : in String;   Options  : in String;
                                                Messages : in String) return Context
   is
      the_Module : constant Module.item := Module.to_Module (Filename, Options);
      Result     :          Context;
   begin
      Result.Folder  := to_unbounded_String (ada.Directories.containing_Directory (to_String (the_Module.Filename)));
      Result.Folders := the_Module.Folders;
      Result.is_CPP  := the_Module.is_CPP;

      read_Messages (Messages, Result);
      read_Headers  (the_Module, Result);

      return Result;
   end to_Context;



   -------------
   --- Placement
   --

   type Kind is (library_File,     -- The line includes a file of swig4ada, or imports a module,
                 a_Type,           -- or is the declaration of one,
                 an_Ignore,        -- or is an '%ignore' or a '%warnfilter',
                 a_Header,         -- or includes a header, or an interface file which may,
                 plain,            -- or is any other code for swig4ada to bind,
                 other);           -- or is none of these.

   subtype added_Kind is Kind range library_File .. an_Ignore;


   function Lines_of (Text : in String) return Filenames.Vector
   is
      Result : Filenames.Vector;
      First  : Positive := Text'First;
   begin
      for Each in Text'Range
      loop
         if Text (Each) = LF
         then
            Result.append (trim (Text (First .. Each - 1), Blanks, Blanks));
            First := Each + 1;
         end if;
      end loop;

      if First <= Text'Last
      then
         Result.append (trim (Text (First .. Text'Last), Blanks, Blanks));
      end if;

      return Result;
   end Lines_of;



   function placed (Added : in String;   the_Kind : in added_Kind;
                                         Comment  : in String;
                                         Text     : in String;
                                         Within   : in Context) return Piece
   --
   -- Puts the Added lines where the headers are read after them. They follow any lines of the
   -- same kind, else are a paragraph of their own, below the Comment.
   --
   is
      the_Lines  : constant Filenames.Vector := Lines_of (Text);
      the_Code   : constant Filenames.Vector := Lines_of (Header.without_Comments (Text));

      the_Header : Natural := 0;           -- The first line which includes a header of the library,
      plain_Line : Natural := 0;           -- or which is itself a declaration.
      first_Type : Natural := 0;           -- The first line which is of a type or an '%ignore'.
      same_Kind  : Natural := 0;           -- The last line which is of the kind,
      early_Kind : Natural := 0;           -- and the last of them with nothing to be bound before it.
      has_Plain  : Boolean := False;       -- There is something to be bound before the line.

      Depth      : Natural := 0;           -- Of the conditional parts which the line is in,
      Condition  : Natural := 0;           -- and the line where the outermost begins.
      Braces     : Natural := 0;           -- How many of them the line is within, as of the body of a '%typemap'.
      Closer     : unbounded_String;       -- What ends the part which the line is in, as %} ends that of a %{.

      Result     : Piece := (Text => <>,
                             Line => the_Lines.last_Index + 1);


      function Code (Each : in Positive) return String
      is (if Each > the_Code.last_Index then "" else the_Code (Each));


      function is_of_Library (Filename : in String) return Boolean
      is (         ada.Directories.Extension (Filename) in "i" | "swg"
          and then found_File (Filename, to_String (Within.Folder), Within.Folders) = "");


      function Kind_of (Line : in String) return Kind
      is
         Included : constant String := Module.Name_in (Line, "%include");
         Imported : constant String := Module.Name_in (Line, "%import");
      begin
         if Line = ""
         then
            return other;

         elsif Included /= ""
         then
            return (if is_of_Library (Included) then library_File else a_Header);

         elsif Imported /= ""
         then
            return (if ada.Directories.Extension (Imported) = "i" then library_File else a_Header);

         elsif        begins_with (Line, "%ignore ")
              or else begins_with (Line, "%warnfilter ")
         then
            return an_Ignore;

         elsif         Line (Line'First) = '%'
              and then (for some Each of Filenames.Vector' (["%inline", "%extend", "%template"]) => begins_with (Line, Each))
         then
            return plain;

         elsif Line (Line'First) in '%' | '#' | '{' | '}'
         then
            return other;

         elsif        (begins_with (Line, "namespace ") and then Line (Line'Last) = '}')     -- As: namespace foo { class Bar; }
              or else (        Line (Line'Last) = ';'
                       and then (for some Each of Filenames.Vector' (["typedef ", "struct ", "class ", "union ", "using "])
                                    => begins_with (Line, Each)))
         then
            return a_Type;

         else
            return plain;
         end if;
      end Kind_of;


      procedure count_Braces (Line : in String)
      is
      begin
         for Each of Line
         loop
            if Each = '{'
            then
               Braces := Braces + 1;

            elsif         Each   = '}'
                 and then Braces > 0
            then
               Braces := Braces - 1;
            end if;
         end loop;
      end count_Braces;


      function Closer_of (Line : in String) return unbounded_String
      --
      -- Empty when the line leaves no part to be ended.
      --
      is
      begin
         if         Index (Line, "%{")  /= 0
           and then Index (Line, "%}")   = 0
         then
            return to_unbounded_String ("%}");

         elsif begins_with (Line, "%define ")
         then
            return to_unbounded_String ("%enddef");

         else
            return null_unbounded_String;
         end if;
      end Closer_of;


      procedure pass_Comment
      --
      -- Moves the place to before the comments and macros which are just above it.
      --
      is
         Above : Natural := Result.Line - 1;
      begin
         while         Above > 0
              and then (        begins_with (Code (Above), "#define ")
                        or else (Code (Above) = "" and then the_Lines (Above) /= ""))     -- A comment.
         loop
            if Index (the_Lines (Above), "*/") /= 0
            then
               while         Above > 1
                    and then Index (the_Lines (Above), "/*") = 0     -- It may have blank lines.
               loop
                  Above := Above - 1;
               end loop;
            end if;

            Result.Line := Above;
            Above       := Above - 1;
         end loop;
      end pass_Comment;

   begin
      for Each in 1 .. the_Lines.last_Index
      loop
         declare
            Line      : constant String := Code (Each);
            line_Kind : constant Kind   := Kind_of (Line);
         begin
            if Closer /= ""
            then
               if Index (Line, to_String (Closer)) /= 0
               then
                  Closer := null_unbounded_String;
               end if;

            elsif Braces > 0
            then
               count_Braces (Line);

            elsif begins_with (Line, "#if")
            then
               Depth     := Depth + 1;
               Condition := (if Depth = 1 then Each else Condition);

            elsif begins_with (Line, "#endif")
            then
               Depth := Natural'Max (Depth, 1) - 1;

            elsif begins_with (Line, "%module")
            then
               Depth := 0;     -- The whole file is in the condition.

            elsif line_Kind = a_Header
            then
               the_Header := (if Depth = 0 then Each else Condition);
               exit;

            else
               if         line_Kind = the_Kind
                 and then Depth     = 0
               then
                  same_Kind  := Each;
                  early_Kind := (if has_Plain then early_Kind else Each);
               end if;

               has_Plain := has_Plain or else line_Kind = plain;

               if         line_Kind in a_Type | an_Ignore
                 and then first_Type = 0
               then
                  first_Type := (if Depth = 0 then Each else Condition);
               end if;

               if         line_Kind in plain | a_Type
                 and then plain_Line = 0
               then
                  plain_Line := (if Depth = 0 then Each else Condition);
               end if;

               Closer := Closer_of (Line);

               if         Closer              = ""
                 and then Index (Line, "%{")  = 0
               then
                  count_Braces (Line);
               end if;
            end if;
         end;
      end loop;

      if the_Header = 0     -- The declarations are in the interface file itself.
      then
         same_Kind := early_Kind;
      end if;

      if same_Kind /= 0
      then
         Result.Line := same_Kind + 1;
         Result.Text := to_unbounded_String (Added);

      else
         if         the_Kind    = library_File
           and then first_Type /= 0
         then
            Result.Line := first_Type;     -- As the types may be made of those which the file declares.

         elsif the_Header /= 0
         then
            Result.Line := the_Header;

         elsif plain_Line /= 0
         then
            Result.Line := plain_Line;
         end if;

         pass_Comment;
         Result.Text := to_unbounded_String (Comment & Added);

         if Result.Line <= the_Lines.last_Index
         then
            append (Result.Text, LF);
         end if;

         if         Result.Line > 1
           and then the_Lines (Result.Line - 1) /= ""
         then
            Result.Text := LF & Result.Text;
         end if;
      end if;

      if         Result.Line > the_Lines.last_Index
        and then Text /= ""
        and then Text (Text'Last) /= LF
      then
         Result.Text := LF & Result.Text;
      end if;

      return Result;
   end placed;



   ---------
   --- Fixes
   --

   function is_There (Line : in String;   Text : in String) return Boolean
   is (Lines_of (Header.without_Comments (Text)).contains (Line));



   function Type_of (Name : in String;   Within : in Context;
                                         Users  : in Header.Name_Set := []) return Natural
   --
   -- Where the type is in those of the headers, or 0 when they do not declare it, or do so in
   -- a way which swig4ada could not read, or ought not to, ahead of them. A type which an
   -- imported module has is not to be declared again, as that would hide the module's.
   --
   -- The Users are the types which are being looked at already, as each uses the next. Two
   -- headers may each have a typedef of the other's type.
   --
   is
      Result : constant Natural := (if    Within.full_Names .contains (Name) then Within.full_Names  (Name)
                                    elsif Within.short_Names.contains (Name) then Within.short_Names (Name)
                                    else                                          0);
   begin
      if        Result = 0
        or else Users.contains (Name)
      then
         return 0;
      end if;

      declare
         full_Name : constant String          := to_String (Within.Types (Result).Name);
         Names     :          Header.Name_Set := Names_in (to_String (Within.Types (Result).Text));
      begin
         if        Within.module_Types.contains (full_Name)
           or else Within.unsure_Types.contains (full_Name)     -- Which of them is right is for the compiler to say.
           or else Names.overlap (Within.Macros)                -- SWIG has not read the macros yet.
           or else Names.contains ("enum")
         then
            return 0;
         end if;

         Names.exclude (Name);
         Names.exclude (full_Name);

         if (for some Each of Names =>         (        begins_with (Each, "__")     -- As the types of the compiler itself.
                                                or else Within.unknown_Types.contains (Each))
                                      and then Type_of (Each, Within, Users.union ([Name])) = 0)
         then
            return 0;
         end if;

         return Result;
      end;
   end Type_of;



   procedure declare_Type (Name : in String;   Within   : in     Context;
                                               Text     : in     String;
                                               Declared : in out Header.Name_Set;
                                               Added    : in out unbounded_String)
   --
   -- Adds the declaration of the type, after those of the types which it uses. Does nothing
   -- when the headers have none to give.
   --
   is
      Found : constant Natural := Type_of (Name, Within);
   begin
      if        Found = 0
        or else Declared.contains (Name)
      then
         return;
      end if;

      Declared.include (Name);

      declare
         Line : constant String := to_String (Within.Types (Found).Text);
      begin
         for Each of Names_in (Line)
         loop
            declare_Type (Each, Within, Text, Declared, Added);
         end loop;

         if not is_There (Line, Text)
         then
            append (Added, Line & LF);
         end if;
      end;
   end declare_Type;



   function Fixes_for (Message : in String;   Within : in Context;
                                              Text   : in String) return Vector
   is
      Result : Vector;


      procedure add (Label : in String;   Files   : in String := "";
                                          Types   : in String := "";
                                          Ignores : in String := "")
      --
      -- Each is of whole lines.
      --
      is
         the_Fix : Item := (Label => to_unbounded_String (Label), others => <>);


         procedure add (Added : in String;   the_Kind : in added_Kind;
                                             Comment  : in String := "")
         is
            Cursor : Positive := 1;
         begin
            if Added /= ""
            then
               declare
                  the_Piece : constant Piece := placed (Added, the_Kind, Comment, Text, Within);
               begin
                  while         Cursor <= the_Fix.Pieces.last_Index
                       and then the_Fix.Pieces (Cursor).Line >= the_Piece.Line
                  loop
                     Cursor := Cursor + 1;
                  end loop;

                  the_Fix.Pieces.insert (Before => Cursor, New_Item => the_Piece);
               end;
            end if;
         end add;

      begin
         add (Ignores, an_Ignore);     -- Of those which go before the same line, the last to be added comes first.
         add (Types,   a_Type,         Comment => "// Types which the headers use before they declare them, or without doing so." & LF);
         add (Files,   library_File);

         Result.append (the_Fix);
      end add;


      procedure add_Type (Name : in String)
      is
         Declared : Header.Name_Set;
         Added    : unbounded_String;
      begin
         if Name = ""
         then
            null;

         elsif Within.library_Files.contains (Name)
         then
            if not is_There (Within.library_Files (Name), Text)
            then
               add (Label => "Add " & Within.library_Files (Name),
                    Files =>          Within.library_Files (Name) & LF);
            end if;

         else
            declare_Type (Name, Within, Text, Declared, Added);

            if Added /= ""
            then
               declare
                  Lines : constant Filenames.Vector := Lines_of (to_String (Added));
               begin
                  add (Label => "Add " & Lines.last_Element,
                       Types => to_String (Added));
               end;
            end if;
         end if;
      end add_Type;


      procedure add_all_Types
      is
         the_Files : unbounded_String;
         the_Types : unbounded_String;
         Declared  : Header.Name_Set;
         Count     : Natural := 0;

         Total     : constant Natural := Natural (Within.unknown_Types.Length);
      begin
         for Each of Within.unknown_Types
         loop
            declare
               prior_Length : constant Natural := Length (the_Files) + Length (the_Types);
            begin
               if Within.library_Files.contains (Each)
               then
                  if         not is_There (Within.library_Files (Each), Text)
                    and then Index (the_Files, Within.library_Files (Each)) = 0
                  then
                     append (the_Files, Within.library_Files (Each) & LF);
                  end if;
               else
                  declare_Type (Each, Within, Text, Declared, the_Types);
               end if;

               if Length (the_Files) + Length (the_Types) > prior_Length
               then
                  Count := Count + 1;
               end if;
            end;
         end loop;

         if Count > (if Result.is_Empty then 0 else 1)
         then
            add (Label =>   "Declare "
                          & (if Count = Total
                             then (if Total = 1 then "the type" else "all" & Total'Image & " types")
                             else trim (Count'Image, ada.Strings.Left) & " of the" & Total'Image & " types")
                          & " which " & (if Total = 1 then "is" else "are") & " not known",
                 Files => to_String (the_Files),
                 Types => to_String (the_Types));
         end if;
      end add_all_Types;


      procedure add_Ignore (Name : in String)
      is
         -- Were a class to ignore a virtual function which its base class leaves to it, then Ada
         -- could not make an object of it. Not every message tells that its function is virtual,
         -- so for a function of a class it is the message alone which is turned off.
         --
         is_of_Class : constant Boolean :=        Index (Message, "Unable to bind the virtual function '") /= 0
                                          or else (        Index (Message, "Unable to bind the function '") /= 0
                                                   and then Index (Message, "' of class '")                 /= 0);
         Line        : constant String  := (if is_of_Class then "%warnfilter (861) " else "%ignore ") & Name & ';';
      begin
         if not is_There (Line, Text)
         then
            add (Label   => "Add " & Line,
                 Ignores => Line & LF);
         end if;
      end add_Ignore;


      function unbound_Name return String
      --
      -- That of the function, or the like, which the message says is not bound.
      --
      is
      begin
         for Each of Filenames.Vector' (["function", "virtual function", "variable", "static member variable", "constant"])
         loop
            declare
               Name : constant String := Quoted (Message, "Unable to bind the " & Each);
            begin
               if Name /= ""
               then
                  return Name;
               end if;
            end;
         end loop;

         return "";
      end unbound_Name;


      function ignored_Name return String
      --
      -- What an '%ignore' must name, or "" when the message is not about something which the
      -- headers declare.
      --
      is
         the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Message);
         Filename  : constant String                     := absolute (to_String (the_Place.Filename), to_String (Within.Folder));
      begin
         if        unbound_Name   = ""
           or else the_Place.Line = 0
           or else not is_Readable (Filename)
         then
            return "";
         end if;

         declare
            Subject    : constant String  := Declaration.Subject (text_File.load (Filename),
                                                                  Name   => unbound_Name,
                                                                  Line   => the_Place.Line,
                                                                  is_CPP => Within.is_CPP);
            Parameters : constant Natural := Index (Subject, " (");
         begin
            if         Parameters /= 0
              and then Names_in (Subject (Parameters .. Subject'Last)).overlap (Within.Macros)
            then
               return Subject (Subject'First .. Parameters - 1);
            end if;

            return Subject;
         end;
      end ignored_Name;


      Operator : constant String := Quoted (Message, "Can't wrap", After => " unless renamed");

   begin
      if Index (Message, "not known") /= 0
      then
         add_Type (unknown_Type (Message));
         add_all_Types;
      end if;

      if begins_with (Operator, "operator ")
      then
         add_Ignore (Operator);

      elsif ignored_Name /= ""
      then
         add_Ignore (ignored_Name);
      end if;

      return Result;
   end Fixes_for;


end swig4ada_GUI.Fix;
