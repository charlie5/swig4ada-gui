with
     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.maps;


package body swig4ada_GUI.Header
is
   use
        ada.Characters.latin_1,
        ada.Strings.fixed,
        ada.Strings.unbounded;


   Blanks : constant ada.Strings.maps.Character_set := ada.Strings.maps.to_Set (' ' & HT & CR);



   function is_Word (Self : in Character) return Boolean
   is
   begin
      return        ada.Characters.handling.is_Alphanumeric (Self)
            or else Self = '_';
   end is_Word;



   function literal_End (Text : in String;   From : in Positive) return Positive
   is
      Quote : constant Character := Text (From);
      Each  :          Positive  := From + 1;
   begin
      while Each <= Text'Last
      loop
         if Text (Each) = Quote
         then
            return Each;

         elsif Text (Each) = LF
         then
            return Each - 1;

         elsif Text (Each) = '\'
         then
            Each := Each + 1;     -- The next character is escaped.
         end if;

         Each := Each + 1;
      end loop;

      return Text'Last;
   end literal_End;



   function without_Comments (Text : in String) return String
   is
      Result : unbounded_String;
      First  : Positive := Text'First;     -- The first character not yet dealt with by 'Result'.
      Cursor : Positive := Text'First;

      lost_Lines : Natural := 0;           -- The line ends which have been dropped since the last which was not.


      function is_At (Pattern : in String) return Boolean
      is
      begin
         return         Cursor + Pattern'Length - 1 <= Text'Last
               and then Text (Cursor .. Cursor + Pattern'Length - 1) = Pattern;
      end is_At;


      procedure drop (Last : in Natural)
      --
      -- Puts a space in the place of the text from the cursor to 'Last'.
      --
      is
      begin
         append (Result, Text (First .. Cursor - 1) & ' ');
         lost_Lines := lost_Lines + Count (Text (Cursor .. Last), [1 => LF]);

         Cursor := Last + 1;
         First  := Cursor;
      end drop;


      function before_next (Pattern : in String;   From : in Positive) return Natural
      is
         Next : constant Natural := (if From > Text'Last then 0 else Index (Text, Pattern, From));
      begin
         if Next = 0
         then   return Text'Last;
         else   return Next - 1;
         end if;
      end before_next;

   begin
      while Cursor <= Text'Last
      loop
         if is_At ("//")
         then
            declare
               Last : Natural := before_next ([1 => LF], From => Cursor);
            begin
               while         Last < Text'Last
                    and then Text (Last) = '\'     -- The comment goes on to the next line.
               loop
                  Last := before_next ([1 => LF], From => Last + 2);
               end loop;

               drop (Last);
            end;

         elsif is_At ("/*")
         then
            drop (Natural'Min (before_next ("*/", From => Cursor + 2) + 2, Text'Last));

         elsif is_At ('\' & LF)
         then
            drop (Cursor + 1);

         elsif is_At ('\' & CR & LF)
         then
            drop (Cursor + 2);

         elsif         Text (Cursor) = LF
              and then lost_Lines    > 0
         then
            append (Result, Text (First .. Cursor) & String' (1 .. lost_Lines => LF));

            lost_Lines := 0;
            Cursor     := Cursor + 1;
            First      := Cursor;

         elsif         Text (Cursor) = '"'
               or else (        Text (Cursor) = '''
                        and then not (Cursor > Text'First and then is_Word (Text (Cursor - 1))))     -- Not the separator of 1'000.
         then
            Cursor := literal_End (Text, From => Cursor) + 1;

         else
            Cursor := Cursor + 1;
         end if;
      end loop;

      append (Result, Text (First .. Text'Last));
      return to_String (Result);
   end without_Comments;



   function to_Header (Text : in String) return Item
   is
      Result : Item;

      -- The conditional parts which the line is in.
      --
      type Condition is (Likely, Doubtful, for_CPP, for_C);

      package Condition_Vectors is new ada.Containers.Vectors (Positive, Condition);

      the_Conditions : Condition_Vectors.Vector;

      -- The macro which each part turns on, where it is but whether that is defined, as of
      -- '#ifdef FOO', '#ifndef FOO' or '#if defined (FOO)', else "".
      --
      package Macro_Vectors is new ada.Containers.Vectors (Positive, unbounded_String);

      the_Macros : Macro_Vectors.Vector;

      -- The latest pieces of the code.
      --
      Prior  : unbounded_String;
      Latest : unbounded_String;

      in_Structure    : Boolean := False;     -- From the word 'struct', or the like, to what may be its members,
      is_Enumeration  : Boolean := False;     -- which are literals where the word was 'enum',
      is_Named        : Boolean := False;     -- of a type with a name, by its tag or a typedef,
      Depth           : Natural := 0;         -- of the parentheses which the latest piece is within,
      structure_Depth : Natural := 0;         -- and those which the word was within.
      in_Typedef      : Boolean := False;     -- From the word 'typedef' to the end of its declaration.

      -- The declarations, by the semicolons which end them.
      --
      package Count_Vectors is new ada.Containers.Vectors (Positive, Natural);

      declaration_Count : Natural := 0;
      prior_Counts      : Count_Vectors.Vector;     -- Of those before each include.


      function is_Within (the_Condition : in Condition) return Boolean
      is (for some Each of the_Conditions => Each = the_Condition);


      function tested_Macro (Directive : in String;   Rest : in String) return String
      --
      -- The macro which the condition of an '#if', '#ifdef' or '#ifndef' turns on, where it is
      -- but whether that is defined, else "".
      --
      is
         function is_Name (Text : in String) return Boolean
         is (Text /= "" and then (for all Each of Text => is_Word (Each)));

      begin
         if Directive in "ifdef" | "ifndef"
         then
            return (if is_Name (Rest) then Rest else "");
         end if;

         declare
            Defined : constant String := trim ((if Rest /= "" and then Rest (Rest'First) = '!' then Rest (Rest'First + 1 .. Rest'Last)
                                                                                               else Rest),
                                               Blanks, Blanks);
            Name    : constant String := (if         Defined'Length > 7
                                            and then Defined (Defined'First .. Defined'First + 6) = "defined"
                                            and then not is_Word (Defined (Defined'First + 7))
                                          then trim (Defined (Defined'First + 7 .. Defined'Last), Blanks, Blanks)
                                          else "");
         begin
            if         Name'Length > 2
              and then Name (Name'First) = '('
              and then Name (Name'Last)  = ')'
            then
               declare
                  Inner : constant String := trim (Name (Name'First + 1 .. Name'Last - 1), Blanks, Blanks);
               begin
                  return (if is_Name (Inner) then Inner else "");
               end;
            end if;

            return (if is_Name (Name) then Name else "");
         end;
      end tested_Macro;


      function needed_Macro return String
      --
      -- That whose definition alone would make the line likely: where but one of the parts which
      -- it is within is doubtful, and that turns on whether the macro is defined.
      --
      is
         Count : Natural := 0;
         Found : unbounded_String;
      begin
         for Each in the_Conditions.first_Index .. the_Conditions.last_Index
         loop
            if the_Conditions (Each) = Doubtful
            then
               Count := Count + 1;
               Found := the_Macros (Each);
            end if;
         end loop;

         return (if Count = 1 then to_String (Found) else "");
      end needed_Macro;


      procedure add_Macro (Name : in String)
      --
      -- A part for C alone is not sure either, as it is so taken where an '#elif' follows a part
      -- for C++, which may test anything: '#if __cplusplus >= 201402L ... #elif defined (_MSC_VER)'.
      -- A '#define' with no name, as '#define (x)', is passed over.
      --
      is
      begin
         if Name = ""
         then
            return;
         end if;

         Result.Macros.include (Name);

         if         not is_Within (Doubtful)
           and then not is_Within (for_C)
         then
            Result.sure_Macros.include (Name);
         end if;
      end add_Macro;


      procedure read_Code      (Line : in String);
      procedure read_Condition (Line : in String);


      procedure read_Directive (Line : in String)
      --
      -- The line is without its '#'.
      --
      is
         Trimmed   : constant String  := trim (Line, Blanks, Blanks);
         last_Word :          Natural := Trimmed'First - 1;
      begin
         while         last_Word < Trimmed'Last
              and then is_Word (Trimmed (last_Word + 1))
         loop
            last_Word := last_Word + 1;
         end loop;

         declare
            Directive : constant String := Trimmed (Trimmed'First .. last_Word);
            Rest      : constant String := trim (Trimmed (last_Word + 1 .. Trimmed'Last), Blanks, Blanks);
         begin
            if Directive in "if" | "ifdef" | "ifndef"
            then
               read_Condition (Rest);

               declare
                  is_Negative : constant Boolean :=         Directive = "ifndef"     -- As of the guard which nearly every header has.
                                                    or else (Rest /= "" and then Rest (Rest'First) = '!');
               begin
                  if Index (Rest, "__cplusplus") /= 0
                  then
                     the_Conditions.append (if is_Negative then for_C else for_CPP);
                  else
                     the_Conditions.append (if is_Negative then Likely else Doubtful);
                  end if;

                  the_Macros.append (to_unbounded_String (tested_Macro (Directive, Rest)));     -- Of use but where the part is doubtful.
               end;

            elsif         Directive in "else" | "elif"
                 and then not the_Conditions.is_Empty
            then
               read_Condition (Rest);

               the_Conditions (the_Conditions.last_Index) := (case the_Conditions.last_Element
                                                              is
                                                                 when Likely   => Doubtful,
                                                                 when Doubtful => (if Directive = "else" then Likely else Doubtful),
                                                                 when for_CPP  => for_C,
                                                                 when for_C    => for_CPP);
               if Directive = "elif"     -- Which tests something else.
               then
                  the_Macros (the_Macros.last_Index) := null_unbounded_String;
               end if;

            elsif         Directive = "endif"
                 and then not the_Conditions.is_Empty
            then
               the_Conditions.delete_last;
               the_Macros    .delete_last;

            elsif is_Within (for_CPP)
            then
               null;

            elsif Directive = "define"
            then
               for Each in Rest'Range
               loop
                  if not is_Word (Rest (Each))
                  then
                     add_Macro (Rest (Rest'First .. Each - 1));
                     exit;

                  elsif Each = Rest'Last
                  then
                     add_Macro (Rest);
                  end if;
               end loop;

               if         Rest /= ""
                 and then (for all Each of Rest => is_Word (Each))
               then
                  Result.empty_Macros.include (Rest);
               else
                  read_Code (Rest);
               end if;

            elsif Directive = "undef"
            then
               if         not is_Within (Doubtful)
                 and then not is_Within (for_C)
               then
                  Result.sure_Macros.exclude (Rest);
               end if;

            elsif         Directive = "include"
                 and then Rest'Length > 2
                 and then Rest (Rest'First) in '"' | '<'
            then
               declare
                  is_Quoted : constant Boolean := Rest (Rest'First) = '"';
                  Last      : constant Natural := Index (Rest, (if is_Quoted then """" else ">"), From => Rest'First + 1);
               begin
                  if Last /= 0
                  then
                     declare
                        Name : constant String := Rest (Rest'First + 1 .. Last - 1);
                     begin
                        Result.Includes.append (Include' (Name         => to_unbounded_String (Name),
                                                          is_Quoted    => is_Quoted,
                                                          is_Doubtful  =>          is_Within (Doubtful)
                                                                          and then not Result.sure_Macros.contains (needed_Macro),
                                                          is_Late      => False,     -- Set when the declarations have been counted.
                                                          needed_Macro => to_unbounded_String (needed_Macro)));
                        prior_Counts.append (declaration_Count);

                        if         not is_Quoted
                          and then Index (Name, ".") = 0     -- As <string>, which only C++ has.
                        then
                           Result.is_CPP := True;
                        end if;
                     end;
                  end if;
               end;
            end if;
         end;
      end read_Directive;


      procedure read_Piece (Piece : in String)
      --
      -- A piece is an identifier, a number, a '::' or any other single character. The signs
      -- of C++ are ones which a C header does not have even when it names something 'class'.
      --
      is
         is_Identifier : constant Boolean := is_Word (Piece (Piece'First));
      begin
         if is_Identifier
         then
            Result.Names.include (Piece);

            if Piece in "struct" | "union" | "class" | "enum"     -- The latest, as in 'struct S *next (struct S *s) { ... }'.
            then
               in_Structure    := True;
               is_Enumeration  := Piece = "enum" or else Latest = "enum";     -- As 'enum class E {'.
               is_Named        := in_Typedef;
               structure_Depth := Depth;

            elsif Piece = "typedef"
            then
               in_Typedef := True;

            elsif to_String (Latest) in "struct" | "union" | "class" | "enum"
            then
               is_Named := True;     -- By its tag.
            end if;

         elsif Piece = "("
         then
            Depth := Depth + 1;

         elsif Piece = ")"
         then
            Depth := (if Depth = 0 then 0 else Depth - 1);

            if         Depth  <  structure_Depth     -- Of a parameter, as of 'int f (struct S *s) { ... }', not of the members which follow,
              and then Latest /= "struct"            -- but not as bullet's 'ATTRIBUTE_ALIGNED16(class) btBoxShape : public ... {'.
              and then Latest /= "union"
              and then Latest /= "class"
            then
               in_Structure := False;
            end if;

         elsif Piece = ";"
         then
            declaration_Count := declaration_Count + 1;
            in_Structure      := False;
            in_Typedef        := False;

         elsif Piece = "{"
         then
            -- An enumeration with no name is no type which a declaration may use, and its
            -- literals are but constants, as those of macros are. One in the body of a macro
            -- counts, as where the macro is used it defines one, as subversion's 'svn_errno_t'.
            --
            Result.has_Structures   := Result.has_Structures   or else (in_Structure and then not is_Enumeration);
            Result.has_Enumerations := Result.has_Enumerations or else (in_Structure and then     is_Enumeration
                                                                                     and then     is_Named);
         end if;

         if Prior = "std" and then Latest = "::" and then is_Identifier
         then
            Result.standard_Names.include (Piece);
         end if;

         if        Piece = "::"
           or else (Latest = "class"     and then is_Identifier)
           or else (Latest = "namespace" and then (is_Identifier or else Piece = "{"))
           or else (Latest = "template"  and then Piece = "<")
         then
            Result.is_CPP := True;
         end if;

         Prior  := Latest;
         Latest := to_unbounded_String (Piece);
      end read_Piece;


      procedure read_Code (Line : in String)
      is
         Cursor : Positive := Line'First;
         Last   : Natural;
      begin
         while Cursor <= Line'Last
         loop
            Last := Cursor;

            if is_Word (Line (Cursor))
            then
               while         Last < Line'Last
                    and then is_Word (Line (Last + 1))
               loop
                  Last := Last + 1;
               end loop;

               read_Piece (Line (Cursor .. Last));

            elsif Line (Cursor) in '"' | '''
            then
               Last := literal_End (Line, From => Cursor);

            elsif Line (Cursor) not in ' ' | HT | CR
            then
               if         Line (Cursor) = ':'
                 and then Cursor < Line'Last
                 and then Line (Cursor + 1) = ':'
               then
                  Last := Cursor + 1;
               end if;

               read_Piece (Line (Cursor .. Last));
            end if;

            Cursor := Last + 1;
         end loop;
      end read_Code;


      procedure read_Condition (Line : in String)
      is
         First : Positive := Line'First;
      begin
         for Each in Line'Range
         loop
            if is_Word (Line (Each))
            then
               if        Each = Line'Last
                 or else not is_Word (Line (Each + 1))
               then
                  Result.tested_Names.include (Line (First .. Each));
               end if;
            else
               First := Each + 1;
            end if;
         end loop;
      end read_Condition;


      Code  : constant String := without_Comments (Text);
      First : Positive        := Code'First;
      Last  : Natural;

   begin
      while First <= Code'Last
      loop
         Last := Index (Code, [1 => LF], From => First);

         if Last = 0
         then
            Last := Code'Last + 1;
         end if;

         declare
            Line  : String renames Code (First .. Last - 1);
            Start : constant Natural := Index (Line, Blanks, Test => ada.Strings.Outside);
         begin
            if Start /= 0
            then
               if Line (Start) = '#'
               then
                  read_Directive (Line (Start + 1 .. Line'Last));

               elsif not is_Within (for_CPP)
               then
                  read_Code (Line);
               end if;
            end if;
         end;

         First := Last + 1;
      end loop;

      for Each in 1 .. Result.Includes.last_Index
      loop
         Result.Includes (Each).is_Late := prior_Counts (Each) > declaration_Count / 2;
      end loop;

      Result.is_Bare := declaration_Count = 0;

      return Result;
   end to_Header;


end swig4ada_GUI.Header;
