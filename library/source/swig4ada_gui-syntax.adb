with
     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.maps.constants,
     ada.Strings.unbounded,
     ada.Unchecked_Deallocation;


package body swig4ada_GUI.Syntax
is
   LF : constant Character := ada.Characters.latin_1.LF;
   HT : constant Character := ada.Characters.latin_1.HT;



   function Spans_of (Text : in String) return Span_Vector
   is
      Result       : Span_Vector;
      Here         : Natural := Text'First;
      Limit        : Natural := Text'Last;     -- The end of what is being read: the Text, or the code of a block.
      block_End    : Natural := 0;             -- The '%' of the '%}' which ends the block being read, or 0 when none is.
      include_Line : Natural := 0;             -- The end of the line of an 'include' or an 'import', where a '<' begins the name of a file.


      function at_Here (Prefix : in String) return Boolean
      is (Here + Prefix'Length - 1 <= Limit and then Text (Here .. Here + Prefix'Length - 1) = Prefix);


      function line_End (From : in Positive) return Natural     -- The last character of the line, less its end.
      is
         Found : constant Natural := ada.Strings.fixed.Index (Text (From .. Limit), [1 => LF]);
      begin
         return (if Found = 0 then Limit else Found - 1);
      end line_End;


      function word_End (From : in Positive) return Natural     -- The last character of the word which begins there.
      is
         Last : Natural := From - 1;
      begin
         while         Last < Limit
           and then Text (Last + 1) in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_'
         loop
            Last := Last + 1;
         end loop;

         return Last;
      end word_End;


      function begins_Line return Boolean     -- Only blanks are ahead of Here on its line.
      is
      begin
         for Each in reverse Text'First .. Here - 1
         loop
            case Text (Each)
            is
               when LF       => return True;
               when ' ' | HT => null;
               when others   => return False;
            end case;
         end loop;

         return True;
      end begins_Line;


      function closing (Quote : in Character) return Natural     -- The quote which ends the one Here, on its line, or 0.
      is
         Last : constant Natural := line_End (Here);
         Each :          Natural := Here + 1;
      begin
         while Each <= Last
         loop
            if Text (Each) = '\'
            then
               Each := Each + 2;

            elsif Text (Each) = Quote
            then
               return Each;

            else
               Each := Each + 1;
            end if;
         end loop;

         return 0;
      end closing;


      function block_Close (From : in Positive) return Positive
      --
      -- The '%' of the '%}' which ends a block whose code begins at From, or the index after the
      -- Text where there is none. As SWIG reads it: the code is not C to it, so a '%}' in a comment
      -- or a string ends it too, and the character after any other '%' is passed over, so '%%}'
      -- does not.
      --
      is
         Each : Natural := From;
      begin
         while Each < Text'Last
         loop
            if Text (Each) = '%'
            then
               if Text (Each + 1) = '}'
               then
                  return Each;
               end if;

               Each := Each + 2;
            else
               Each := Each + 1;
            end if;
         end loop;

         return Text'Last + 1;
      end block_Close;


      procedure add (Kind : in Syntax.Kind;   Last : in Natural)     -- From Here, which then goes after it.
      is
      begin
         Result.append (Span'(Kind, Here, Last));
         Here := Last + 1;
      end add;


      procedure add_Word (Kind : in Syntax.Kind;   Last : in Natural)     -- Of a directive or the preprocessor, from its '%' or '#'.
      is
         use ada.Strings;
      begin
         if fixed.Trim (Text (Here + 1 .. Last), Both) in "include" | "import"
         then
            include_Line := line_End (Here);
         end if;

         add (Kind, Last);
      end add_Word;

   begin
      while Here <= Text'Last
      loop
         if Here > Limit     -- At the '%}' of a block.
         then
            Limit     := Text'Last;
            block_End := 0;
            add (Directive, Here + 1);

         elsif at_Here ("//")
         then
            add (Comment, line_End (Here));

         elsif at_Here ("/*")
         then
            declare
               Close : constant Natural := ada.Strings.fixed.Index (Text (Here + 2 .. Limit), "*/");
            begin
               add (Comment, (if Close = 0 then Limit else Close + 1));
            end;

         elsif block_End = 0 and then at_Here ("%{")
         then
            add (Directive, Here + 1);

            block_End := block_Close (From => Here);
            Limit     := block_End - 1;

            if Limit >= Here
            then
               Result.append (Span'(Code, Here, Limit));
            end if;

         elsif         block_End = 0
           and then Here < Limit
           and then Text (Here)     = '%'
           and then Text (Here + 1) in 'a' .. 'z' | 'A' .. 'Z' | '_'
         then
            add_Word (Directive, word_End (Here + 1));

         elsif Text (Here) = '#' and then begins_Line
         then
            declare
               Start : Natural := Here + 1;
            begin
               while         Start <= Limit
                 and then Text (Start) in ' ' | HT
               loop
                  Start := Start + 1;
               end loop;

               add_Word (Preprocessor, word_End (Start));
            end;

         elsif Text (Here) = '"'
         then
            add (Literal, (if closing ('"') = 0 then line_End (Here) else closing ('"')));

         elsif Text (Here) = ''' and then closing (''') /= 0
         then
            add (Literal, closing ('''));

         elsif         Text (Here) = '<'
           and then Here <= include_Line
           and then ada.Strings.fixed.Index (Text (Here .. include_Line), ">") /= 0
         then
            add (Literal, ada.Strings.fixed.Index (Text (Here .. include_Line), ">"));
            include_Line := 0;

         else
            Here := Here + 1;
         end if;
      end loop;

      return Result;
   end Spans_of;



   ---------
   --- Ada
   --

   Reserved : constant String :=   " abort abs abstract accept access aliased all and array at begin body case constant declare delay"
                                 & " delta digits do else elsif end entry exception exit for function generic goto if in interface is"
                                 & " limited loop mod new not null of or others out overriding package parallel pragma private"
                                 & " procedure protected raise range record rem renames requeue return reverse select separate some"
                                 & " subtype synchronized tagged task terminate then type until use when while with xor ";
   --
   -- Those of Ada 2022, each between blanks.


   function Ada_Spans_of (Text : in String) return Span_Vector
   is
      function is_of_Word (Char : in Character) return Boolean
      is (Char in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' or else Character'Pos (Char) >= 16#80#);     -- A byte of UTF-8 is of a letter.

      Result : Span_Vector;
      Here   : Natural := Text'First;
   begin
      while Here <= Text'Last
      loop
         declare
            Char : constant Character := Text (Here);
            Last :          Natural   := Here;
         begin
            if         Char = '-'
              and then Here < Text'Last
              and then Text (Here + 1) = '-'
            then
               Last := ada.Strings.fixed.Index (Text, [1 => LF], From => Here);
               Last := (if Last = 0 then Text'Last else Last - 1);
               Result.append (Span' (Comment, Here, Last));

            elsif Char = '"'     -- A string, in which '""' is a quote, and which a line end ends, where it is not closed.
            then
               Last := Here + 1;

               while Last <= Text'Last
                 and then Text (Last) /= LF
               loop
                  if Text (Last) = '"'
                  then
                     exit when Last = Text'Last or else Text (Last + 1) /= '"';
                     Last := Last + 1;
                  end if;

                  Last := Last + 1;
               end loop;

               if Last > Text'Last or else Text (Last) = LF
               then
                  Last := Last - 1;
               end if;

               Result.append (Span' (Literal, Here, Last));

            elsif      Char = '''
              and then Here + 2 <= Text'Last
              and then Text (Here + 2) = '''
              and then not (Here > Text'First and then is_of_Word (Text (Here - 1)))     -- Not an attribute, nor a qualified expression (T'('x')).
            then
               Last := Here + 2;
               Result.append (Span' (Literal, Here, Last));

            elsif is_of_Word (Char)
            then
               while Last < Text'Last and then is_of_Word (Text (Last + 1))
               loop
                  Last := Last + 1;
               end loop;

               if         (Here = Text'First or else Text (Here - 1) /= ''')     -- Not an attribute.
                 and then ada.Strings.fixed.Index (Reserved, " " & ada.Strings.fixed.Translate (Text (Here .. Last), ada.Strings.maps.constants.lower_case_Map) & " ") /= 0
               then
                  Result.append (Span' (Directive, Here, Last));
               end if;
            end if;

            Here := Last + 1;
         end;
      end loop;

      return Result;
   end Ada_Spans_of;



   function Indentation (Line : in String) return String
   is
      Last : Natural := Line'First - 1;
   begin
      while Last < Line'Last
        and then Line (Last + 1) in ' ' | HT
      loop
         Last := Last + 1;
      end loop;

      return Line (Line'First .. Last);
   end Indentation;



   function Brackets_at (Text : in String;   Index : in Positive) return Bracket_Pair
   is
      Spans : constant Span_Vector := Spans_of (Text);


      function span_at (Place : in Positive) return Natural
      --
      -- The index among the Spans of the innermost which has the Place, as a comment in a block
      -- of code, or 0 where none has it.
      --
      is
         Found : Natural := 0;
      begin
         for Each in Spans.first_Index .. Spans.last_Index     -- They are in the order of their first characters,
         loop                                                  -- so one within another comes after it.
            exit when Spans (Each).First > Place;

            if Place <= Spans (Each).Last
            then
               Found := Each;
            end if;
         end loop;

         return Found;
      end span_at;


      function fence_Pair (Within : in Positive) return Bracket_Pair
      --
      -- Of the '%{' or '%}' which the span of the index Within is. No directive is read within a
      -- block, so that which is next after a '%{' is its '%}', if it has one, and that which is
      -- next ahead of a '%}' is its '%{'.
      --
      is
         Own : constant Bracket := (Spans (Within).First, Spans (Within).Last);
      begin
         if Text (Own.Last) = '{'
         then
            for Each in Within + 1 .. Spans.last_Index
            loop
               if Spans (Each).Kind = Directive
               then
                  return (Own, Match => (Spans (Each).First, Spans (Each).Last));
               end if;
            end loop;
         else
            for Each in reverse Spans.first_Index .. Within - 1
            loop
               if Spans (Each).Kind = Directive
               then
                  return (Own, Match => (Spans (Each).First, Spans (Each).Last));
               end if;
            end loop;
         end if;

         return (Own, Match => <>);
      end fence_Pair;


      function pair_at (Place : in Positive) return Bracket_Pair
      --
      -- Of the bracket at the Place, or none where it is not one.
      --
      is
         type Flags      is array (Positive range <>) of Boolean;
         type Flags_view is access Flags;

         procedure free is new ada.Unchecked_Deallocation (Flags, Flags_view);

         Within : constant Natural   := span_at (Place);
         Char   : constant Character := Text (Place);
      begin
         if         Within /= 0
           and then Spans (Within).Kind = Directive
           and then Text (Spans (Within).First .. Spans (Within).Last) in "%{" | "%}"
         then
            return fence_Pair (Within);
         end if;

         if        Char not in '(' | ')' | '[' | ']' | '{' | '}'
           or else (Within /= 0 and then Spans (Within).Kind /= Code)     -- In a comment or a string.
         then
            return (others => <>);
         end if;

         declare
            Lo      : constant Positive  := (if Within = 0 then Text'First else Spans (Within).First);     -- What it is matched in: the code of
            Hi      : constant Natural   := (if Within = 0 then Text'Last  else Spans (Within).Last);      -- its block, else the whole text.
            Opens   : constant Boolean   := Char in '(' | '[' | '{';
            Partner : constant Character := (case Char is
                                                when '(' => ')',   when ')' => '(',
                                                when '[' => ']',   when ']' => '[',
                                                when '{' => '}',   when others => '{');
            Skipped :          Flags_view := new Flags'(Lo .. Hi => False);     -- Of each other span, as a comment, or a block where it is outside of them.
            Depth   :          Natural    := 0;                                 -- Of the brackets of its kind which are open between.
            Each    :          Integer    := Place;
         begin
            for Other in Spans.first_Index .. Spans.last_Index
            loop
               if Other /= Within
               then
                  for Skip in Integer'Max (Spans (Other).First, Lo) .. Integer'Min (Spans (Other).Last, Hi)
                  loop
                     Skipped (Skip) := True;
                  end loop;
               end if;
            end loop;

            loop
               Each := (if Opens then Each + 1 else Each - 1);
               exit when Each not in Lo .. Hi;

               if not Skipped (Each)
               then
                  if Text (Each) = Char
                  then
                     Depth := Depth + 1;

                  elsif Text (Each) = Partner
                  then
                     if Depth = 0
                     then
                        free (Skipped);
                        return ((Place, Place), Match => (Each, Each));
                     end if;

                     Depth := Depth - 1;
                  end if;
               end if;
            end loop;

            free (Skipped);
            return ((Place, Place), Match => <>);
         end;
      end pair_at;

   begin
      if Index <= Text'Last
      then
         declare
            Found : constant Bracket_Pair := pair_at (Index);
         begin
            if Found.Own.First /= 0
            then
               return Found;
            end if;
         end;
      end if;

      if Index > Text'First
      then
         return pair_at (Index - 1);
      end if;

      return (others => <>);
   end Brackets_at;



   function Swapped (First : in String;   Second : in String) return String
   is
   begin
      if        Second'Length = 0
        or else Second (Second'Last) = LF
        or else First'Length = 0
        or else First (First'Last) /= LF
      then
         return Second & First;
      end if;

      return Second & LF & First (First'First .. First'Last - 1);
   end Swapped;



   ------------
   --- Comments
   --

   function is_Blank (Char : in Character) return Boolean
   is (Char = ' ' or Char = HT);


   function Indent_of (Line : in String) return Natural
   --
   -- How many blanks it begins with.
   --
   is
      Result : Natural := 0;
   begin
      while Result < Line'Length
        and then is_Blank (Line (Line'First + Result))
      loop
         Result := Result + 1;
      end loop;

      return Result;
   end Indent_of;


   function is_Blank_Line (Line : in String) return Boolean
   is (Indent_of (Line) = Line'Length);


   function is_Commented (Line : in String) return Boolean
   is
      First : constant Positive := Line'First + Indent_of (Line);
   begin
      return First + 1 <= Line'Last
             and then Line (First .. First + 1) = "//";
   end is_Commented;



   generic
      with procedure take (Line : in String);
   procedure for_each_Line (Lines : in String);
   --
   -- Takes each line of the Lines, without its line end. Lines which end with one have no line
   -- after it.

   procedure for_each_Line (Lines : in String)
   is
      First : Positive := Lines'First;
   begin
      for Index in Lines'Range
      loop
         if Lines (Index) = LF
         then
            take (Lines (First .. Index - 1));
            First := Index + 1;
         end if;
      end loop;

      if First <= Lines'Last
      then
         take (Lines (First .. Lines'Last));
      end if;
   end for_each_Line;



   function are_Commented (Lines : in String) return Boolean
   is
      any_Line  : Boolean := False;     -- A line is not blank,
      each_Line : Boolean := True;      -- and each such begins a comment.


      procedure take (Line : in String)
      is
      begin
         if not is_Blank_Line (Line)
         then
            any_Line  := True;
            each_Line := each_Line and is_Commented (Line);
         end if;
      end take;

      procedure take_all is new for_each_Line (take);

   begin
      take_all (Lines);
      return any_Line and each_Line;
   end are_Commented;



   function Toggled (Lines : in String) return String
   is
      use ada.Strings.unbounded;

      Commented : constant Boolean := are_Commented (Lines);
      Least     :          Natural := Natural'Last;     -- The least indentation of the lines which are not blank.
      Result    :          unbounded_String;
      is_First  :          Boolean := True;


      procedure measure (Line : in String)
      is
      begin
         if not is_Blank_Line (Line)
         then
            Least := Natural'Min (Least, Indent_of (Line));
         end if;
      end measure;


      procedure toggle (Line : in String)
      is
         First : constant Positive := Line'First + Indent_of (Line);
      begin
         if not is_First
         then
            append (Result, LF);
         end if;

         is_First := False;

         if is_Blank_Line (Line)
         then
            append (Result, Line);

         elsif Commented
         then
            declare
               After : constant Positive := First + 2;     -- That which follows the '//'.
            begin
               append (Result, Line (Line'First .. First - 1));
               append (Result, Line ((if After <= Line'Last and then Line (After) = ' ' then After + 1 else After) .. Line'Last));
            end;

         else
            append (Result, Line (Line'First .. Line'First + Least - 1) & "// " & Line (Line'First + Least .. Line'Last));
         end if;
      end toggle;

      procedure measure_all is new for_each_Line (measure);
      procedure toggle_all  is new for_each_Line (toggle);

   begin
      measure_all (Lines);
      toggle_all  (Lines);

      if Lines'Length > 0 and then Lines (Lines'Last) = LF
      then
         append (Result, LF);
      end if;

      return to_String (Result);
   end Toggled;


end swig4ada_GUI.Syntax;
