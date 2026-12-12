with
     ada.Characters.latin_1,
     ada.Strings.fixed;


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


end swig4ada_GUI.Syntax;
