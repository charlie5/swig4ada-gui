with
     swig4ada_GUI.Syntax,

     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Strings.fixed;


package body swig4ada_GUI.Directive
is
   use
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;



   function make (Label       : in String;   Explanation      : in String;
                  Text        : in String;   Example          : in String := "";
                                             unnamed_Selected : in String := "";
                                             named_Selected   : in String := "";
                  Group       : in Positive) return Item
   is (Label            => to_unbounded_String (Label),
       Explanation      => to_unbounded_String (Explanation),
       Text             => to_unbounded_String (Text),
       Example          => to_unbounded_String (Example),
       unnamed_Selected => to_unbounded_String (unnamed_Selected),
       named_Selected   => to_unbounded_String (named_Selected),
       Group            => Group);



   function Directives return Vector
   is
      inline_Text : constant String := "// Declarations, with their code.";
      extend_Text : constant String := "   // The functions to add, with their code.";
   begin
      return [make ("%include ""header.h""",
                    "Binds the declarations of a header. SWIG does not follow an #include, so put the headers whose types it uses ahead of it.",
                    "%include ""header.h""",                          unnamed_Selected => "header.h",                          Group => 1),

              make ("%import ""header.h""",
                    "Gives the types and macros of a header, or of another module, and does not bind them. Put it ahead of the library files.",
                    "%import ""header.h""",                           unnamed_Selected => "header.h",                          Group => 1),

              make ("%{ #include ""header.h"" %}",
                    "Code for the wrapper file alone, such as the headers which it must include to compile.",
                    "%{" & LF & "#include ""header.h""" & LF & "%}",  unnamed_Selected => "header.h",                          Group => 1),

              make ("%ignore name;",
                    "Leaves a declaration out of the binding. Put it ahead of the header which declares it.",
                    "%ignore @;",                                     "name",     unnamed_Selected => "name",                  Group => 2),

              make ("%rename (new_name) name;",
                    "Gives a declaration another name in Ada. Put it ahead of the header which declares it.",
                    "%rename (new_name) @;",                          "old_name", unnamed_Selected => "new_name",
                                                                                  named_Selected   => "new_name",              Group => 2),

              make ("%warnfilter (861) name;",
                    "Turns off a warning about a declaration: 861 is that it is not bound. Put it ahead of the header which declares it.",
                    "%warnfilter (861) @;",                           "name",     unnamed_Selected => "name",                  Group => 2),

              make ("%template (int_Vector) std::vector<int>;",
                    "Names an instance of a template, which binds it. Put it after the headers which declare its types.",
                    "%template ($_Vector) std::vector<@>;",           "int",      unnamed_Selected => "int_Vector) std::vector<int",   Group => 3),

              make ("%feature(""notabstract"") Class;",
                    "Says that a class is not abstract, where SWIG takes it for one as a definition is not shown to it. Put it ahead of the class.",
                    "%feature(""notabstract"") @;",                   "Class",    unnamed_Selected => "Class",                 Group => 3),

              make ("%feature(""director"") Class;",
                    "Lets Ada override the virtual functions of a class, by the package Director of its binding. Put it ahead of the class.",
                    "%feature(""director"") @;",                      "Class",    unnamed_Selected => "Class",                 Group => 3),

              make ("%exceptionclass Class;",
                    "With -cpp-exceptions, gives a class which C++ throws an exception, Thrown, for a handler of Ada to name. Put it ahead of the class.",
                    "%exceptionclass @;",                             "Class",    unnamed_Selected => "Class",                 Group => 3),

              make ("%extend Class { ... }",
                    "Adds functions to a class, whose code is compiled into the wrapper file.",
                    "%extend @" & LF & "{" & LF & extend_Text & LF & "}",
                                                                      "Class",    unnamed_Selected => "Class",
                                                                                  named_Selected   => extend_Text,             Group => 3),

              make ("%newobject function;",
                    "Says that a function returns what its caller is to free, by the procedure free_<function> beside it. Put it ahead of the function.",
                    "%newobject @;",                                  "function", unnamed_Selected => "function",              Group => 4),

              make ("%apply int *OUTPUT { int *name };",
                    "With <typemaps.i>, makes a pointer parameter of that name an output (OUTPUT), an input by value (INPUT), or both (INOUT).",
                    "%apply int *OUTPUT { int *@ };",                 "name",     unnamed_Selected => "name",                  Group => 4),

              make ("%constant int NAME = 0;",
                    "Adds a constant to the binding, of the type and the value given.",
                    "%constant int @ = 0;",                           "NAME",     unnamed_Selected => "NAME",
                                                                                  named_Selected   => "0",                     Group => 4),

              make ("%inline %{ ... %}",
                    "Code which is both compiled into the wrapper file and bound, such as a function which the library lacks.",
                    "%inline %{" & LF & inline_Text & LF & "%}",      unnamed_Selected => inline_Text,                         Group => 4)];
   end Directives;



   function library_Files return Vector
   is
      function File (Name : in String;   Explanation : in String;
                                         Group       : in Positive) return Item
      is (make ("%include <" & Name & ">", Explanation, "%include <" & Name & ">", Group => Group));

      Named : constant String := ", of which each instance is named with %template.";

   begin
      return [File ("std_string.i",      "Binds std::string.",                                                       1),
              File ("std_wstring.i",     "Binds std::wstring.",                                                      1),
              File ("std_u16string.i",   "Binds std::u16string and std::u32string.",                                 1),
              File ("std_string_view.i", "Binds std::string_view, of C++17.",                                        1),

              File ("std_vector.i",      "Binds std::vector"   & Named,                                              2),
              File ("std_list.i",        "Binds std::list"     & Named,                                              2),
              File ("std_deque.i",       "Binds std::deque"    & Named,                                              2),
              File ("std_set.i",         "Binds std::set"      & Named,                                              2),
              File ("std_multiset.i",    "Binds std::multiset" & Named,                                              2),
              File ("std_map.i",         "Binds std::map"      & Named,                                              2),
              File ("std_multimap.i",    "Binds std::multimap" & Named,                                              2),
              File ("std_pair.i",        "Binds std::pair"     & Named,                                              2),
              File ("std_stack.i",       "Binds std::stack"    & Named,                                              2),
              File ("std_complex.i",     "Binds std::complex"  & Named,                                              2),
              File ("stl.i",             "Includes the files of the string, the vector, the map and the pair.",      2),

              File ("std_shared_ptr.i",  "Binds std::shared_ptr" & Named,                                            3),
              File ("std_unique_ptr.i",  "Binds std::unique_ptr, for objects which are moved and not copied.",      3),
              File ("std_function.i",    "Binds std::function" & Named,                                              3),

              File ("std_except.i",      "Declares the standard exceptions, so that a class derived from one is laid out, and with -cpp-exceptions has an exception of Ada.", 4),
              File ("std_iostream.i",    "Binds the streams, such as std::ostream, which are used by pointer.",      4),
              File ("std_sstream.i",     "Binds the string streams, which are used by pointer.",                     4),

              File ("sys_types.i",       "Declares off_t, ssize_t, pid_t, time_t and the other types of POSIX.",     5),
              File ("sys_socket.i",      "Declares socklen_t and sa_family_t, of the sockets of POSIX.",             5),
              File ("stdint.i",          "Declares intmax_t, int_fast32_t, int_least16_t and the like.",             5),
              File ("limits.i",          "Declares CHAR_BIT, and the least and the greatest of each integer type.",  5),
              File ("file.i",            "Declares FILE, of the C library, which is used by pointer.",               5),

              File ("typemaps.i",        "Gives INPUT, OUTPUT and INOUT, for %apply to a pointer parameter.",        6),
              File ("carrays.i",         "Gives %array_class, which makes a class of an array of a type.",           6),
              File ("cpointer.i",        "Gives %pointer_class, which makes a class of one object of a type.",       6)];
   end library_Files;



   function is_of_Name (Each : in Character) return Boolean
   is (Each in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | ':' | '~');



   function name_Start (Line : in String;   Index : in Positive) return Positive
   is
      Last  : constant Positive := Integer'Min (Index, Line'Last + 1);
      First :          Positive := Last;
   begin
      while First > Line'First and then is_of_Name (Line (First - 1))
      loop
         First := First - 1;
      end loop;

      while First < Last and then Line (First) = ':'     -- As '::foo', from the outermost scope.
      loop
         First := First + 1;
      end loop;

      return First;
   end name_Start;



   function Completions (Typed : in String;   Names : in Header.Name_Set;
                                                Most  : in Positive) return Filenames.Vector
   is
      use ada.Characters.handling;

      use type Filenames.Vector;

      lower_Typed : constant String := to_Lower (Typed);

      Whole : Filenames.Vector;     -- Those which begin with what has been Typed,
      Ended : Filenames.Vector;     -- those whose last parts are it,
      Inner : Filenames.Vector;     -- those which begin with it less outer scopes,
      Cased : Filenames.Vector;     -- and those which do either as the case may be.


      function begins_with (Name : in String;   Prefix : in String) return Boolean
      is (Name'Length >= Prefix'Length and then Name (Name'First .. Name'First + Prefix'Length - 1) = Prefix);


      function inner_begins_with (Name : in String;   Prefix : in String) return Boolean
      --
      -- What comes after a '::' of the Name begins with the Prefix.
      --
      is
      begin
         for Each in Name'First .. Name'Last - 1
         loop
            if         Name (Each .. Each + 1) = "::"
              and then begins_with (Name (Each + 2 .. Name'Last), Prefix)
            then
               return True;
            end if;
         end loop;

         return False;
      end inner_begins_with;


      function begins_with_Cased (Name : in String) return Boolean
      --
      -- The Name begins with what has been Typed, or does less outer scopes, as the case may be.
      --
      is
         lower_Name : constant String := to_Lower (Name);
      begin
         return begins_with (lower_Name, lower_Typed) or else inner_begins_with (lower_Name, lower_Typed);
      end begins_with_Cased;


      Result : Filenames.Vector;

   begin
      for Name of Names
      loop
         exit when Natural (Whole.Length) = Most;     -- So the rest would not be offered.

         if begins_with (Name, Typed)
         then
            Whole.append (Name);

         elsif inner_begins_with (Name, Typed)
         then
            if Name (Name'Last - Typed'Length - 1 .. Name'Last) = "::" & Typed     -- Which is long enough, as it has '::' and Typed.
            then   Ended.append (Name);
            else   Inner.append (Name);
            end if;

         elsif begins_with_Cased (Name)
         then
            Cased.append (Name);
         end if;
      end loop;

      Result := Whole & Ended & Inner & Cased;

      if Natural (Result.Length) > Most
      then
         Result.set_Length (ada.Containers.Count_Type (Most));
      end if;

      return Result;
   end Completions;



   function Explanation_at (Line : in String;   Index : in Positive) return String
   is
      function is_of_Word (Each : in Character) return Boolean
      is (Each in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_');


      function quoted (Label : in String) return String
      --
      -- The first text of the Label within quotes, as the feature of a '%feature', else "".
      --
      is
         First : constant Natural := ada.Strings.fixed.Index (Label, """");
         Last  : constant Natural := (if First = 0 then 0 else ada.Strings.fixed.Index (Label, """", From => First + 1));
      begin
         return (if Last = 0 then "" else Label (First + 1 .. Last - 1));
      end quoted;


      Start : Natural := Index;     -- That of the '%' of the directive.
      Stop  : Positive;             -- One past the last of its word.
   begin
      if Index not in Line'Range
      then
         return "";
      end if;

      declare     -- A library file which an '%include' names.
         Open  : constant Natural := ada.Strings.fixed.Index (Line (Line'First .. Index), "<", Going => ada.Strings.Backward);
         Close : constant Natural := ada.Strings.fixed.Index (Line (Index .. Line'Last),  ">");
      begin
         if         Open  /= 0
           and then Close /= 0     -- A '>' between them leaves no name of a file.
         then
            for Each of library_Files
            loop
               if to_String (Each.Label) = "%include " & Line (Open .. Close)
               then
                  return to_String (Each.Explanation);
               end if;
            end loop;
         end if;
      end;

      if         Line (Index) in '{' | '}'
        and then Index > Line'First
      then
         Start := Index - 1;

      elsif is_of_Word (Line (Index))
      then
         while Start > Line'First and then is_of_Word (Line (Start - 1))
         loop
            Start := Start - 1;
         end loop;

         Start := Start - 1;
      end if;

      if        Start < Line'First
        or else Line (Start) /= '%'
      then
         return "";
      end if;

      Stop := Start + 1;

      if Stop <= Line'Last and then Line (Stop) in '{' | '}'
      then
         Stop := Stop + 1;
      else
         while Stop <= Line'Last and then is_of_Word (Line (Stop))
         loop
            Stop := Stop + 1;
         end loop;
      end if;

      declare
         Word  : constant String := (if         Start < Line'Last
                                       and then Line (Start + 1) = '}' then "%{"                     -- A '%}' ends a '%{'.
                                                                       else Line (Start .. Stop - 1));
         Found : unbounded_String;     -- The explanation of the one directive of the Word,
         Count : Natural := 0;         -- of how many.
      begin
         if Word'Length < 2
         then
            return "";
         end if;

         for Each of Directives
         loop
            declare
               Label : constant String := to_String (Each.Label);
            begin
               if         Label'Length > Word'Length
                 and then Label (Label'First .. Label'First + Word'Length - 1) = Word
                 and then not is_of_Word (Label (Label'First + Word'Length))
               then
                  if         quoted (Label) /= ""
                    and then ada.Strings.fixed.Index (Line, """" & quoted (Label) & """") /= 0     -- The feature which the Line names.
                  then
                     return to_String (Each.Explanation);
                  end if;

                  Count := Count + 1;
                  Found := Each.Explanation;
               end if;
            end;
         end loop;

         return (if Count = 1 then to_String (Found) else "");     -- Of several, as of '%feature', none is told of where none fits the Line.
      end;
   end Explanation_at;



   function Name_at (Line : in String;   Index : in Positive) return String
   is
      use ada.Strings.fixed;

      First : Positive := Integer'Min (Index, Line'Last + 1);
      Last  : Natural  := First - 1;

      Start : constant Natural := Index_non_Blank (Line);
      Words : constant String  := (if Start = 0 then "" else Line (Start .. Line'Last));


      function begins_with (Prefix : in String) return Boolean
      is (Words'Length >= Prefix'Length and then Words (Words'First .. Words'First + Prefix'Length - 1) = Prefix);

   begin
      if        begins_with ("#include")
        or else begins_with ("%include")
        or else begins_with ("%import")
      then
         return "";
      end if;

      while First > Line'First and then is_of_Name (Line (First - 1))
      loop
         First := First - 1;
      end loop;

      while Last < Line'Last and then is_of_Name (Line (Last + 1))
      loop
         Last := Last + 1;
      end loop;

      while First <= Last and then Line (First) = ':'     -- As '::foo', from the outermost scope.
      loop
         First := First + 1;
      end loop;

      while Last >= First and then Line (Last) = ':'
      loop
         Last := Last - 1;
      end loop;

      if        First > Last
        or else Line (First) in '0' .. '9'
        or else (First > Line'First and then Line (First - 1) in '%' | '#')
      then
         return "";
      end if;

      return Line (First .. Last);
   end Name_at;



   function filled (the_Item : in Item;   Name : in String) return Insertion
   is
      Used   : constant String  := (if Name = "" then to_String (the_Item.Example) else Name);
      Colons : constant Natural := ada.Strings.fixed.Index (Used, "::", Going => ada.Strings.Backward);
      Short  : constant String  := (if Colons = 0 then Used else Used (Colons + 2 .. Used'Last));
      Text   : unbounded_String;
   begin
      for Each of to_String (the_Item.Text)
      loop
         case Each
         is
            when '@'    => append (Text, Used);
            when '$'    => append (Text, Short);
            when others => append (Text, Each);
         end case;
      end loop;

      append (Text, LF);

      declare
         Selected : constant String  := to_String (if Name = "" or else the_Item.Example = ""
                                                   then the_Item.unnamed_Selected
                                                   else the_Item.named_Selected);
         First    : constant Natural := (if Selected = "" then 0 else Index (Text, Selected));
      begin
         return (Text  => Text,
                 First => First,
                 Last  => (if First = 0 then 0 else First + Selected'Length - 1));
      end;
   end filled;



   function Place_for (Line : in String;   Index : in Positive) return Place
   is
   begin
      if ada.Strings.fixed.Index_non_Blank (Line) = 0
      then
         return Within;

      elsif Index > Line'Last
      then
         return After;

      else
         return Before;
      end if;
   end Place_for;



   function without_Comments (Text : in String) return String
   --
   -- The Text, with each character of its comments but a line end made a space, so that all
   -- else keeps its place, as the comments are found by Syntax, which reads them as SWIG does.
   --
   is
      use type Syntax.Kind;

      Result : String := Text;
   begin
      for Each of Syntax.Spans_of (Text)
      loop
         if Each.Kind = Syntax.Comment
         then
            for Within in Each.First .. Each.Last
            loop
               if Result (Within) /= LF
               then
                  Result (Within) := ' ';
               end if;
            end loop;
         end if;
      end loop;

      return Result;
   end without_Comments;



   procedure scan (Plain : in out String;   Names : in out named_Vectors.Vector)
   --
   -- Finds the names in the Plain text of an interface file, which is less its comments, each
   -- character of which is a space, and blanks the directives which name them and the code of
   -- the blocks but for '%inline'.
   --
   is
      use ada.Strings.fixed;

      Line    : Positive := 1;                -- That of the text at Counted.
      Counted : Positive := Plain'First;
      Each    : Positive := Plain'First;


      procedure count_to (Index : in Positive)
      is
      begin
         for Within in Counted .. Index - 1
         loop
            if Plain (Within) = LF
            then
               Line := Line + 1;
            end if;
         end loop;

         Counted := Integer'Max (Counted, Index);
      end count_to;


      procedure blank (First : in Positive;   Last : in Natural)
      is
      begin
         for Within in First .. Last
         loop
            if Plain (Within) /= LF
            then
               Plain (Within) := ' ';
            end if;
         end loop;
      end blank;


      function found (Pattern : in String;   From : in Positive) return Natural
      is (if From > Plain'Last then 0 else Index (Plain, Pattern, From => From));


      function is_Blank (Index : in Positive) return Boolean
      is (Plain (Index) in ' ' | ada.Characters.latin_1.HT | ada.Characters.latin_1.CR | LF);


      function after_Blanks (From : in Positive) return Positive
      is
         Result : Positive := From;
      begin
         while Result <= Plain'Last and then is_Blank (Result)
         loop
            Result := Result + 1;
         end loop;

         return Result;
      end after_Blanks;


      function Word_at (From : in Positive) return String
      --
      -- The word of letters, digits and '_' which begins at From, or "".
      --
      is
         Last : Natural := From - 1;
      begin
         while Last < Plain'Last and then Plain (Last + 1) in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_'
         loop
            Last := Last + 1;
         end loop;

         return Plain (From .. Last);
      end Word_at;


      function after_String (First : in Positive) return Positive
      --
      -- After the string whose '"' is at First, or the end of its line where it has no end.
      --
      is
         Result : Positive := First + 1;
      begin
         while Result <= Plain'Last
         loop
            case Plain (Result)
            is
               when '\'    =>   Result := Result + 2;
               when '"'    =>   return Result + 1;
               when LF     =>   return Result;
               when others =>   Result := Result + 1;
            end case;
         end loop;

         return Plain'Last + 1;
      end after_String;


      function after_Pair (First : in Positive) return Positive
      --
      -- After the parentheses or the braces whose '(' or '{' is at First, with those within them.
      --
      is
         Open   : constant Character := Plain (First);
         Close  : constant Character := (if Open = '(' then ')' else '}');
         Depth  :          Natural   := 0;
         Result :          Positive  := First;
      begin
         while Result <= Plain'Last
         loop
            if Plain (Result) = '"'
            then
               Result := after_String (Result);

            elsif Plain (Result) = Open
            then
               Depth  := Depth  + 1;
               Result := Result + 1;

            elsif Plain (Result) = Close
            then
               Depth  := Depth  - 1;
               Result := Result + 1;

               if Depth = 0
               then
                  return Result;
               end if;

            else
               Result := Result + 1;
            end if;
         end loop;

         return Plain'Last + 1;
      end after_Pair;


      function directive_End (From : in Positive) return Positive
      --
      -- The last character of the directive whose name ends just ahead of From: its ';', or the
      -- end of the value or the code which it ends with, as '%feature("docstring") f "...";' and
      -- '%feature("except") f { ... }' do. Where it has no end, as ahead of the next directive,
      -- that of what it has.
      --
      is
         Cursor : Positive := From;
         Last   : Positive := From - 1;     -- Of what is not blank so far.
         Close  : Natural;
      begin
         while Cursor <= Plain'Last
         loop
            case Plain (Cursor)
            is
               when ';' =>
                  return Cursor;

               when '{' =>
                  return after_Pair (Cursor) - 1;

               when '"' | '(' =>
                  Cursor := (if Plain (Cursor) = '"' then after_String (Cursor) else after_Pair (Cursor));
                  Last   := Cursor - 1;

               when '%' =>
                  if Cursor < Plain'Last and then Plain (Cursor + 1) = '{'
                  then
                     Close := found ("%}", From => Cursor + 2);
                     return (if Close = 0 then Plain'Last else Close + 1);
                  end if;

                  return Last;     -- Another directive begins.

               when others =>
                  if not is_Blank (Cursor)
                  then
                     Last := Cursor;
                  end if;

                  Cursor := Cursor + 1;
            end case;
         end loop;

         return Last;
      end directive_End;


      function is_Inline (Block : in Positive) return Boolean
      --
      -- Whether the block, whose '%{' is at Block, is of '%inline'.
      --
      is
         Last : Natural := Block - 1;
      begin
         while Last >= Plain'First and then is_Blank (Last)
         loop
            Last := Last - 1;
         end loop;

         return         Last - 6 >= Plain'First
                and then Plain (Last - 6 .. Last) = "%inline";
      end is_Inline;


      procedure read_Directive (Start : in Positive;   Word : in String)
      --
      -- That whose '%' is at Start, and its name, after which Each is put.
      --
      is
         Cursor : Positive := after_Blanks (Start + 1 + Word'Length);
         First  : Positive;
      begin
         if Cursor <= Plain'Last and then Plain (Cursor) = '('
         then
            Cursor := after_Blanks (after_Pair (Cursor));
         end if;

         while Cursor <= Plain'Last and then Plain (Cursor) = ':'     -- As '::foo', of the outermost scope.
         loop
            Cursor := Cursor + 1;
         end loop;

         First := Cursor;

         while Cursor <= Plain'Last and then is_of_Name (Plain (Cursor))
         loop
            Cursor := Cursor + 1;
         end loop;

         declare
            Last   : Natural           := Cursor - 1;
            Next   : constant Positive := after_Blanks (Cursor);
            Colons : Natural;
         begin
            while Last >= First and then Plain (Last) = ':'
            loop
               Last := Last - 1;
            end loop;

            Colons := Index (Plain (First .. Last), "::", Going => ada.Strings.Backward);

            if         Last >= First
              and then Plain (First) not in '0' .. '9'
              and then Index (Plain (First .. Last), "~") = 0                                     -- Of a destructor,
              and then Plain ((if Colons = 0 then First else Colons + 2) .. Last) /= "operator"     -- of an operator,
              and then (Next > Plain'Last or else Plain (Next) /= '<')                            -- or of an instance of a template.
            then
               count_to (Start);
               Names.append (Named' (Kind  => named_Kind'Value (Word),
                                     Name  => to_unbounded_String (Plain (First .. Last)),
                                     Line  => Line,
                                     Place => (First, Last),
                                     Whole => (Start, directive_End (From => Cursor))));
            end if;
         end;

         blank (Start, Cursor - 1);
         Each := Cursor;
      end read_Directive;

   begin
      while Each <= Plain'Last
      loop
         if Plain (Each) = '"'
         then
            Each := after_String (Each);

         elsif Plain (Each) = '%'
         then
            declare
               Word : constant String := (if Each = Plain'Last then "" else Word_at (Each + 1));
               Last : Natural;
            begin
               if Each < Plain'Last and then Plain (Each + 1) = '{'
               then
                  Last := found ("%}", From => Each + 2);
                  Last := (if Last = 0 then Plain'Last else Last + 1);

                  if not is_Inline (Each)
                  then
                     blank (Each, Last);
                  end if;

                  Each := Last + 1;

               elsif Word = "define"
               then
                  Last := found ("%enddef", From => Each + 1);
                  Each := (if Last = 0 then Plain'Last + 1 else Last + 7);

               elsif Word in "ignore" | "rename" | "warnfilter" | "feature" | "newobject"
               then
                  read_Directive (Each, Word);

               else
                  Each := Each + 1 + Word'Length;
               end if;
            end;

         else
            Each := Each + 1;
         end if;
      end loop;
   end scan;



   function Names_in (Text : in String) return named_Vectors.Vector
   is
      Plain  : String := without_Comments (Text);
      Result : named_Vectors.Vector;
   begin
      scan (Plain, Result);
      return Result;
   end Names_in;



   function own_Text (Text : in String) return String
   is
      use ada.Strings.fixed;

      Plain   : String := without_Comments (Text);
      Ignored : named_Vectors.Vector;
      First   : Positive := Plain'First;
      Last    : Natural;
   begin
      scan (Plain, Ignored);

      while First <= Plain'Last
      loop
         Last := Index (Plain (First .. Plain'Last), [1 => LF]);
         Last := (if Last = 0 then Plain'Last else Last - 1);

         declare
            Line : constant String := Trim (Plain (First .. Last), ada.Strings.Left);
            Ends : Natural         := Line'First;     -- Of its first word.
         begin
            if Line /= ""
            then
               while         Ends < Line'Last
                 and then ada.Characters.handling.is_Letter (Line (Ends + 1))
               loop
                  Ends := Ends + 1;
               end loop;

               if Line (Line'First .. Ends) in "%include" | "%import" | "%module"     -- Which declares nothing, though the name of its file is of words.
               then
                  Plain (First .. Last) := [others => ' '];
               end if;
            end if;
         end;

         First := Last + 2;
      end loop;

      return Plain;
   end own_Text;



   function names_Member (Names : in named_Vectors.Vector;   Member : in String;
                                                              Kind   : in named_Kind) return Boolean
   is
      use ada.Strings.fixed;

      subtype Renaming is named_Kind range Ignore .. Rename;     -- Those which SWIG keeps in one table, by the new name.


      function is_Kept_alike (Other : in named_Kind) return Boolean
      is (if Kind in Renaming then Other in Renaming
                              else Other = Kind and then Kind /= Feature);

   begin
      for Each of Names
      loop
         declare
            Name : constant String := to_String (Each.Name);
         begin
            if         is_Kept_alike (Each.Kind)
              and then Index (Name, "::") /= 0     -- Of a class, as one with no scope is kept apart, and that of the base comes first.
              and then (   Name = Member
                        or (    Member'Length > Name'Length + 2
                            and then Member (Member'Last - Name'Length - 1 .. Member'Last) = "::" & Name))
            then
               return True;
            end if;
         end;
      end loop;

      return False;
   end names_Member;



   function nearest (Names : in named_Vectors.Vector;   Name : in String;
                                                         Line : in Positive) return Natural
   is
      Result   : Natural := 0;
      Distance : Natural := Natural'Last;     -- In lines, of the Result.
   begin
      for Each in Names.first_Index .. Names.last_Index
      loop
         if         Names (Each).Name = Name
           and then abs (Names (Each).Line - Line) < Distance
         then
            Result   := Each;
            Distance := abs (Names (Each).Line - Line);
         end if;
      end loop;

      return Result;
   end nearest;



   function Edits_for (Changes : in change_Vectors.Vector;   Text : in String) return edit_Vectors.Vector
   is
      type Wanted is
         record
            is_Wanted : Boolean := False;     -- Whether a Change is of it,
            To        : unbounded_String;     -- and the name to change it to, or "" to remove the directive.
         end record;

      Names  : constant named_Vectors.Vector := Names_in (Text);
      Wants  : array (1 .. Natural (Names.Length)) of Wanted;     -- For each of the Names.
      Result : edit_Vectors.Vector;
   begin
      for Each of Changes
      loop
         declare
            Index : constant Natural := nearest (Names, to_String (Each.Name), Each.Line);
         begin
            if         Index /= 0
              and then not Wants (Index).is_Wanted
            then
               Wants (Index) := (is_Wanted => True,
                                 To        => Each.To);
            end if;
         end;
      end loop;

      for Each in reverse Wants'Range
      loop
         if Wants (Each).is_Wanted
         then
            declare
               Place : Extent := (if Wants (Each).To = "" then Removal_of (Names (Each), Text)
                                                          else Names (Each).Place);
            begin
               if not Result.is_Empty
               then
                  Place.Last := Natural'Min (Place.Last, Result.last_Element.Place.First - 1);
               end if;

               Result.append (Edit' (Place => Place,
                                     By    => Wants (Each).To,
                                     Name  => Names (Each).Name));
            end;
         end if;
      end loop;

      return Result;
   end Edits_for;



   function Removal_of (the_Named : in Named;   Text : in String) return Extent
   is
      use ada.Characters.latin_1,
          ada.Strings.fixed;

      First : Positive := the_Named.Whole.First;     -- Of the blanks ahead of the directive,
      Last  : Natural  := the_Named.Whole.Last;      -- and of those after it, with a comment which ends on its line.


      procedure skip_Blanks
      is
      begin
         while Last < Text'Last and then Text (Last + 1) in ' ' | HT | CR
         loop
            Last := Last + 1;
         end loop;
      end skip_Blanks;


      Close : Natural;

   begin
      while First > Text'First and then Text (First - 1) in ' ' | HT
      loop
         First := First - 1;
      end loop;

      skip_Blanks;

      if Last + 2 <= Text'Last and then Text (Last + 1 .. Last + 2) = "//"
      then
         Close := Index (Text, [1 => LF], From => Last + 1);
         Last  := (if Close = 0 then Text'Last else Close - 1);

      elsif Last + 2 <= Text'Last and then Text (Last + 1 .. Last + 2) = "/*"
      then
         Close := Index (Text, "*/", From => Last + 3);

         if         Close /= 0
           and then Index (Text (Last + 1 .. Close), [1 => LF]) = 0     -- It ends on the line, so that no part of it is left.
         then
            Last := Close + 1;
            skip_Blanks;
         end if;
      end if;

      declare
         at_Start : constant Boolean := First = Text'First or else Text (First - 1) = LF;
         at_End   : constant Boolean := Last  = Text'Last  or else Text (Last  + 1) = LF;
      begin
         if at_Start and at_End
         then
            return (First, (if Last = Text'Last then Last else Last + 1));     -- The lines, with their ends.

         elsif at_End
         then
            return (First, Last);

         else
            return (the_Named.Whole.First, Last);
         end if;
      end;
   end Removal_of;



   ------------
   --- Messages
   --

   no_Header : constant String := " is declared in no header which this file binds.";


   function not_Declared (Filename : in String;   the_Named : in Named) return String
   is
   begin
      return  Filename & ":" & ada.Strings.fixed.Trim (the_Named.Line'Image, ada.Strings.Left)
            & ": " & to_String (the_Named.Name) & no_Header;
   end not_Declared;



   function undeclared_Name (Message : in String) return String
   is
      use ada.Strings.fixed;
   begin
      if         Message'Length <= no_Header'Length
        or else Message (Message'Last - no_Header'Length + 1 .. Message'Last) /= no_Header
      then
         return "";
      end if;

      declare
         Rest  : String  renames Message (Message'First .. Message'Last - no_Header'Length);
         Colon : constant Natural := Index (Rest, ": ", Going => ada.Strings.Backward);
      begin
         if         Colon = 0
           or else Index (Rest (Colon + 2 .. Rest'Last), " ") /= 0
         then
            return "";
         end if;

         return Rest (Colon + 2 .. Rest'Last);
      end;
   end undeclared_Name;



   not_Seen_Text : constant String := " is declared only where swig4ada does not see it: in ";


   function not_Seen (Filename : in String;   the_Named : in Named;
                                              Header    : in String;
                                              Line      : in Positive;
                                              Part      : in String;
                                              Part_Line : in Positive) return String
   is
   begin
      return  Filename & ":" & ada.Strings.fixed.Trim (the_Named.Line'Image, ada.Strings.Left)
            & ": " & to_String (the_Named.Name) & not_Seen_Text & Header & ", line" & Line'Image
            & ", within '" & Part & "' of line" & Part_Line'Image & ".";
   end not_Seen;



   function unseen_Name (Message : in String) return String
   is
      use ada.Strings.fixed;

      Marker : constant Natural := Index (Message, not_Seen_Text);
      Rest   : String  renames Message (Message'First .. Marker - 1);     -- Empty, where it has none.
      Colon  : constant Natural := Index (Rest, ": ", Going => ada.Strings.Backward);
   begin
      if        Colon = 0
        or else Index (Rest (Colon + 2 .. Rest'Last), " ") /= 0
      then
         return "";
      end if;

      return Rest (Colon + 2 .. Rest'Last);
   end unseen_Name;



   renamed_Text : constant String := " is renamed to ";
   renamed_Tail : constant String := " by a macro which swig4ada comes to only after this directive, so the directive does nothing.";


   function renamed_Message (Filename : in String;   the_Named : in Named;
                                                     Seen      : in String) return String
   is
   begin
      return  Filename & ":" & ada.Strings.fixed.Trim (the_Named.Line'Image, ada.Strings.Left)
            & ": " & to_String (the_Named.Name) & renamed_Text & Seen & renamed_Tail;
   end renamed_Message;



   function renamed_Part (Message : in String;   is_Seen : in Boolean) return String
   --
   -- The name of the directive which a message of renamed_Message tells of, else that which
   -- swig4ada sees in its place, where is_Seen; or "" for any other message.
   --
   is
      use ada.Strings.fixed;

      Marker : constant Natural := Index (Message, renamed_Text);
   begin
      if        Marker = 0
        or else Message'Length < renamed_Tail'Length
        or else Message (Message'Last - renamed_Tail'Length + 1 .. Message'Last) /= renamed_Tail
      then
         return "";
      end if;

      declare
         Rest  : String  renames Message (Message'First .. Marker - 1);
         Colon : constant Natural := Index (Rest, ": ", Going => ada.Strings.Backward);
         Seen  : String  renames Message (Marker + renamed_Text'Length .. Message'Last - renamed_Tail'Length);
      begin
         if        Colon = 0
           or else Colon + 2 > Rest'Last
           or else Index (Rest (Colon + 2 .. Rest'Last), " ") /= 0
           or else Seen = ""
           or else Index (Seen, " ") /= 0
         then
            return "";
         end if;

         return (if is_Seen then Seen else Rest (Colon + 2 .. Rest'Last));
      end;
   end renamed_Part;



   function renamed_Name (Message : in String) return String
   is (renamed_Part (Message, is_Seen => False));



   function renamed_To (Message : in String) return String
   is (renamed_Part (Message, is_Seen => True));



   changed_To : constant String := " is changed to ";


   function changed_Message (Filename : in String;   Line : in Positive;
                                                     From : in String;
                                                     To   : in String) return String
   is
   begin
      return Filename & ":" & ada.Strings.fixed.Trim (Line'Image, ada.Strings.Left) & ": " & From & changed_To & To & ".";
   end changed_Message;



   the_Directive_of : constant String := "The directive of ";
   is_Removed       : constant String := " is removed.";


   function removed_Message (Filename : in String;   Line : in Positive;
                                                     Name : in String) return String
   is
   begin
      return Filename & ":" & ada.Strings.fixed.Trim (Line'Image, ada.Strings.Left) & ": " & the_Directive_of & Name & is_Removed;
   end removed_Message;



   checked : constant String := "Checked ";


   function Note (the_Named : in Named;   Places : in acted_Vectors.Vector;
                                          Kind   : in acted_Kind;
                                          is_Own : in Boolean) return String
   is
      use
           ada.Strings,
           ada.Strings.fixed;

      most_Shown : constant := 6;

      Prefix     : constant String := "%" & ada.Characters.handling.to_Lower (the_Named.Kind'Image) & " of " & to_String (the_Named.Name) & ": ";


      function Image (Number : in Natural) return String
      is (trim (Number'Image, Left));


      function Lines return String
      --
      -- Those of the Places, by header, as 'nav.hpp lines 24, 25; more.h line 3'.
      --
      is
         Result : unbounded_String;
         Shown  : Natural := 0;
      begin
         for Index in Places.first_Index .. Places.last_Index
         loop
            exit when Shown = most_Shown;

            if        Index = Places.first_Index
              or else Places (Index).Header /= Places (Index - 1).Header
            then
               declare
                  Run : Natural := 0;     -- Of the Places of the header, which are together, as far as they are shown.
               begin
                  for Other in Index .. Places.last_Index
                  loop
                     exit when Places (Other).Header /= Places (Index).Header
                       or else Run = most_Shown - Shown;
                     Run := Run + 1;
                  end loop;

                  append (Result, (if Index = Places.first_Index then "" else "; ")
                                & Places (Index).Header
                                & (if Run = 1 then " line " else " lines "));
               end;
            else
               append (Result, ", ");
            end if;

            append (Result, Image (Places (Index).Line));
            Shown := Shown + 1;
         end loop;

         if Shown < Natural (Places.Length)
         then
            append (Result, " and" & Natural'Image (Natural (Places.Length) - Shown) & " more");
         end if;

         return to_String (Result);
      end Lines;


      Count   : constant Natural := Natural (Places.Length);
      Derived :          Natural := 0;

   begin
      if Places.is_Empty
      then
         return Prefix & (if is_Own then "no header which this file binds declares it, but the file names it outside its directives, as %inline may declare it."
                                    else "no header which this file binds declares it, so the directive does nothing.");
      end if;

      case Kind
      is
         when Defined =>
            return Prefix & "the macro of " & Lines & ". F12 shows it.";

         when Mentioned =>
            return Prefix & "no declaration of it is seen, but " & Lines & " names it, as where a macro declares it. F12 shows it.";

         when Declared =>
            for Each of Places
            loop
               Derived := Derived + (if Each.Derived then 1 else 0);
            end loop;

            return Prefix & Image (Count) & (if Count = 1 then " declaration, " else " declarations, ") & Lines
                   & (if    Derived = 0                    then ""
                      elsif Derived = 1 and then Count = 1 then ", in a derived class"
                      elsif Derived = Count                then ", all in derived classes"
                      elsif Derived = 1                    then ", 1 of them in a derived class"
                      else                                      ", " & Image (Derived) & " of them in derived classes")
                   & (if Count = 1 then ". F12 shows it." else ". F12 shows each in turn.");
      end case;
   end Note;



   not_Looked : constant String := " is in no folder which swig4ada looks in.";


   function not_Found (Filename : in String;   Line : in Positive;
                                               Kind : in String;
                                               Name : in String) return String
   is
   begin
      return  Filename & ":" & ada.Strings.fixed.Trim (Line'Image, ada.Strings.Left)
            & ": " & Name & ", which " & Kind & " names," & not_Looked;
   end not_Found;



   function Summary (Names   : in Natural;   Headers : in Natural;
                     Missing : in Natural;   Sure    : in Natural;
                     Unfound : in Natural := 0;
                     Unseen  : in Natural := 0;
                     Renamed : in Natural := 0) return String
   is
      function Count_of (Number : in Natural;   Noun : in String) return String
      is (ada.Strings.fixed.Trim (Number'Image, ada.Strings.Left) & " " & Noun & (if Number = 1 then "" else "s"));

      Unfound_Files : constant String := Count_of (Unfound, "file") & " which this file includes " & (if Unfound = 1 then "is" else "are") & " not found";
   begin
      if Headers = 0
      then
         return checked & "no name of directives, in no header, as " & Unfound_Files & ".";
      end if;

      return  checked & Count_of (Names, "name") & " of directives, in " & Count_of (Headers, "header")
            & (if    Missing = 0 then ": each is declared."
               elsif Missing = 1 then ": 1 is not, so its directive does nothing, unless a macro makes the name."
               else                   ":" & Missing'Image & " are not, so their directives do nothing, unless a macro makes the name.")
            & (if    Sure    = 0 then ""
               elsif Missing = 1 then " It has but one near name, and the menu of its message changes it to that."
               elsif Sure    = 1 then " 1 of them has but one near name, and the menu of its message changes it to that."
               else                   Sure'Image & " of them have but one near name, and the menu of a message changes each to it.")
            & (if    Unseen  = 0 then ""
               elsif Unseen  = 1 then " 1 is declared only where swig4ada does not see it, so its directive does nothing" & (if Missing = 0 then "." else " either.")
               else                   Unseen'Image & " are declared only where swig4ada does not see them, so their directives do nothing" & (if Missing = 0 then "." else " either."))
            & (if    Renamed = 0 then ""
               elsif Renamed = 1 then " 1 is renamed by a macro which swig4ada comes to only after its directive, so that does nothing"
                                      & (if Missing = 0 and Unseen = 0 then "." else " either.")
                                      & " The menu of its message changes it to the name which swig4ada sees."
               else                   Renamed'Image & " are renamed by macros which swig4ada comes to only after their directives, so those do nothing"
                                      & (if Missing = 0 and Unseen = 0 then "." else " either.")
                                      & " The menu of a message changes each to the name which swig4ada sees.")
            & (if Unfound = 0 then ""
               else " " & Unfound_Files & ", so what " & (if Unfound = 1 then "it declares" else "they declare") & " is not looked in.");
   end Summary;



   function is_of_Check (Message : in String) return Boolean
   is
      use ada.Strings.fixed;

      Changed : constant Natural := Index (Message, changed_To);
      Removed : constant Natural := Index (Message, ": " & the_Directive_of);
   begin
      if         Removed /= 0
        and then Message'Length > is_Removed'Length
        and then Message (Message'Last - is_Removed'Length + 1 .. Message'Last) = is_Removed
      then
         declare
            Name : String renames Message (Removed + 2 + the_Directive_of'Length .. Message'Last - is_Removed'Length);
         begin
            return         Name'Length > 0
                   and then Index (Name, " ") = 0;
         end;
      end if;

      if        undeclared_Name (Message) /= ""
        or else unseen_Name     (Message) /= ""
        or else renamed_Name    (Message) /= ""
        or else (         Message'Length > not_Looked'Length                                     -- Of not_Found.
                 and then Message (Message'Last - not_Looked'Length + 1 .. Message'Last) = not_Looked
                 and then Index (Message, ", which %") /= 0)
        or else (         Message'Length > checked'Length
                 and then Message (Message'First .. Message'First + checked'Length - 1) = checked
                 and then Index (Message, " of directives, in ") /= 0)
      then
         return True;
      end if;

      if        Changed = 0
        or else Message (Message'Last) /= '.'
      then
         return False;
      end if;

      declare
         From  : String renames Message (Message'First .. Changed - 1);
         To    : String renames Message (Changed + changed_To'Length .. Message'Last - 1);
         Colon : constant Natural := Index (From, ": ", Going => ada.Strings.Backward);
      begin
         return         Colon /= 0
                and then Colon + 2 <= From'Last
                and then Index (From (Colon + 2 .. From'Last), " ") = 0
                and then To'Length > 0
                and then Index (To, " ") = 0;
      end;
   end is_of_Check;


end swig4ada_GUI.Directive;
