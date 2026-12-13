with
     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.maps.constants;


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



   function Brackets_of (Text  : in String;
                         Spans : in Span_Vector) return Bracket_Vector
   is
      type Bracket_Kind is (Round, Square, Curly);

      package index_Vectors is new ada.Containers.Vectors (Positive, Positive);

      type Stacks is array (Bracket_Kind) of index_Vectors.Vector;
      --
      -- Of the brackets of each kind which are yet to be closed, by their indices among the
      -- Result, the last opened last.

      Result   : Bracket_Vector;
      Outside  : Stacks;                -- Those outside of each block,
      Inside   : Stacks;                -- and those in the code of that being read.
      Here     : Positive := Text'First;     -- The first character which is yet to be read.
      code_End : Natural  := 0;              -- The last of the code of the block being read, or 0 where none is.
      Fence    : Natural  := 0;              -- The index among the Result of the '%{' of the block which is open, or 0 where none is.


      function kind_of (Char : in Character) return Bracket_Kind
      is (case Char is
             when '(' | ')' => Round,
             when '[' | ']' => Square,
             when others    => Curly);


      procedure close (Own : in Bracket;   Open : in out Natural)     -- That which is Open, if any, by its index among the Result.
      is
      begin
         if Open = 0
         then
            Result.append (Bracket_Pair'(Own, Match => <>));
         else
            declare
               Opener : constant Bracket := Result (Open).Own;     -- A copy, as the Result is not to be appended to while an element of it is referred to.
            begin
               Result (Open).Match := Own;
               Result.append (Bracket_Pair'(Own, Match => Opener));
               Open := 0;
            end;
         end if;
      end close;


      procedure read (Last : in Natural;   Open : in out Stacks)     -- From Here, which then goes after it.
      is
      begin
         for Each in Here .. Last
         loop
            case Text (Each)
            is
               when '(' | '[' | '{' =>
                  Result.append (Bracket_Pair'(Own => (Each, Each), Match => <>));
                  Open (kind_of (Text (Each))).append (Result.last_Index);

               when ')' | ']' | '}' =>
                  declare
                     Pending : index_Vectors.Vector renames Open (kind_of (Text (Each)));
                     Opened  : Natural := (if Pending.is_Empty then 0 else Pending.last_Element);
                  begin
                     close ((Each, Each), Opened);

                     if not Pending.is_Empty
                     then
                        Pending.delete_Last;
                     end if;
                  end;

               when others =>
                  null;
            end case;
         end loop;

         Here := Last + 1;
      end read;


      procedure leave_Code     -- Reads the rest of the code of the block, whose brackets which are still open have no pair.
      is
      begin
         read (code_End, Inside);
         code_End := 0;
         Inside   := [others => index_Vectors.Empty_Vector];
      end leave_Code;

   begin
      for Each of Spans
      loop
         if         code_End /= 0
           and then Each.First > code_End
         then
            leave_Code;
         end if;

         if code_End = 0     -- No span is in another but in code.
         then   read (Each.First - 1, Outside);
         else   read (Each.First - 1, Inside);
         end if;

         if Each.Kind = Code
         then
            code_End := Each.Last;

         else
            if Each.Kind = Directive and then Text (Each.First .. Each.Last) = "%{"
            then
               Result.append (Bracket_Pair'(Own => (Each.First, Each.Last), Match => <>));
               Fence := Result.last_Index;

            elsif Each.Kind = Directive and then Text (Each.First .. Each.Last) = "%}"
            then
               close ((Each.First, Each.Last), Fence);
            end if;

            Here := Each.Last + 1;
         end if;
      end loop;

      if code_End /= 0
      then
         leave_Code;
      end if;

      read (Text'Last, Outside);
      return Result;
   end Brackets_of;



   function Brackets_at (Brackets : in Bracket_Vector;   Index : in Positive) return Bracket_Pair
   is
      function pair_at (Place : in Natural) return Bracket_Pair     -- By halves, as they are in order.
      is
         Low  : Positive := Brackets.first_Index;
         High : Natural  := Brackets.last_Index;
      begin
         while Low <= High
         loop
            declare
               Middle : constant Positive := (Low + High) / 2;
            begin
               if    Brackets (Middle).Own.Last  < Place then   Low  := Middle + 1;
               elsif Brackets (Middle).Own.First > Place then   High := Middle - 1;
               else                                             return Brackets (Middle);
               end if;
            end;
         end loop;

         return (others => <>);
      end pair_at;

      Found : constant Bracket_Pair := pair_at (Index);
   begin
      if Found.Own.First /= 0
      then
         return Found;
      end if;

      return pair_at (Index - 1);
   end Brackets_at;



   function Brackets_at (Text : in String;   Index : in Positive) return Bracket_Pair
   is
   begin
      return Brackets_at (Brackets_of (Text, Spans_of (Text)), Index);
   end Brackets_at;



   function Outline_of (Text : in String) return heading_Vectors.Vector
   is
      use ada.Strings,
          ada.Strings.fixed,
          ada.Strings.unbounded;

      Spans    : constant Span_Vector := Spans_of (Text);
      Blanks   : constant ada.Strings.maps.Character_Set := ada.Strings.maps.to_Set (' ' & HT & ada.Characters.latin_1.CR);
      Result   :          heading_Vectors.Vector;
      Line     :          Positive := 1;              -- That of Counted.
      Counted  :          Positive := Text'First;     -- The first character whose line end is yet to be counted.
      code_End :          Natural  := 0;              -- The last character of the code of the block which was read last.


      function line_End (From : in Positive) return Natural     -- The last character of the line, less its end.
      is
         Found : constant Natural := Index (Text (From .. Text'Last), [1 => LF]);
      begin
         return (if Found = 0 then Text'Last else Found - 1);
      end line_End;


      function first_Line (Code : in Span) return String     -- Of the Code which is not blank, after the line of its '%{'.
      is
         First : Natural := Index (Text (Code.First .. Code.Last), [1 => LF]);
      begin
         while First /= 0
         loop
            declare
               Last : constant Natural := Natural'Min (line_End (First + 1), Code.Last);
            begin
               if Index (Text (First + 1 .. Last), Blanks, Test => Outside) /= 0
               then
                  return Trim (Text (First + 1 .. Last), Blanks, Blanks);
               end if;

               First := (if Last < Code.Last then Last + 1 else 0);
            end;
         end loop;

         return "";
      end first_Line;

   begin
      for Index_of in Spans.first_Index .. Spans.last_Index
      loop
         declare
            the_Span   : Span renames Spans (Index_of);
            line_Ahead : constant Natural  := Ada.Strings.fixed.Index (Text (Text'First .. the_Span.First - 1), [1 => LF], Going => Backward);
            line_Start : constant Positive := (if line_Ahead = 0 then Text'First else line_Ahead + 1);
         begin
            for Each in Counted .. the_Span.First - 1
            loop
               if Text (Each) = LF
               then
                  Line := Line + 1;
               end if;
            end loop;

            Counted := the_Span.First;

            if the_Span.Kind = Code
            then
               code_End := the_Span.Last;

            elsif     the_Span.Kind in Directive | Preprocessor
              and then the_Span.First > code_End                                                     -- Not in the code of a block,
              and then Text (the_Span.First .. the_Span.Last) /= "%}"                                -- nor its end,
              and then Ada.Strings.fixed.Index (Text (line_Start .. the_Span.First - 1), Blanks, Test => Outside) = 0     -- and first on its line.
            then
               declare
                  Last : Natural := line_End (the_Span.First);
               begin
                  for Later in Index_of + 1 .. Spans.last_Index
                  loop
                     exit when Spans (Later).First > Last;

                     if Spans (Later).Kind = Comment
                     then
                        Last := Spans (Later).First - 1;
                        exit;
                     end if;
                  end loop;

                  declare
                     Heading_Text : constant String   := Trim (Text (the_Span.First .. Last), Blanks, Blanks);     -- Of no blanks ahead.
                     code_First   : constant Positive := the_Span.First + Heading_Text'Length;                       -- Where the code would begin, of a
                     Code_Line    :          unbounded_String;                                                        -- block which the line ends with.
                  begin
                     if         Heading_Text'Length >= 2
                       and then Heading_Text (Heading_Text'Last - 1 .. Heading_Text'Last) = "%{"
                     then
                        for Later in Index_of + 1 .. Spans.last_Index     -- The last code which begins by there, as that of a block
                        loop                                              -- ahead on the line has no line end, so no first line.
                           exit when Spans (Later).First > code_First;

                           if Spans (Later).Kind = Code
                           then
                              Code_Line := to_unbounded_String (first_Line (Spans (Later)));
                           end if;
                        end loop;
                     end if;

                     Result.append (Heading'(Line   => Line,
                                             Column => the_Span.First - line_Start + 1,
                                             Text   => (if Code_Line = "" then to_unbounded_String (Heading_Text)
                                                                          else Heading_Text & " " & Code_Line)));
                  end;
               end;
            end if;
         end;
      end loop;

      return Result;
   end Outline_of;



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
