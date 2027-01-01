with
     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Containers.indefinite_hashed_Maps,
     ada.Containers.indefinite_Vectors,
     ada.Strings.fixed,
     ada.Strings.Hash,
     ada.Strings.maps,
     ada.unchecked_Conversion,
     GNAT.OS_Lib,
     interfaces;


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



   function body_First (Definition : in String) return Positive
   --
   -- Where the body of the Definition, the rest of a '#define', begins: after its name, and
   -- the parameters which follow that without a blank between.
   --
   is
      Cursor : Positive := Definition'First;
   begin
      while Cursor <= Definition'Last and then is_Word (Definition (Cursor))
      loop
         Cursor := Cursor + 1;
      end loop;

      if         Cursor <= Definition'Last
        and then Definition (Cursor) = '('
      then
         declare
            the_End : constant Natural := Index (Definition (Cursor .. Definition'Last), ")");
         begin
            Cursor := (if the_End = 0 then Definition'Last + 1 else the_End + 1);
         end;
      end if;

      return Cursor;
   end body_First;



   function has_Code_Word (Text : in String;   Word : in String) return Boolean
   --
   -- Whether the Text has the Word, but in a literal, as tclTomMathDecls.h's macro of
   -- TclBNInitBignumFromLong has its name only in the message of a string.
   --
   is
      Cursor : Positive := Text'First;
      Last   : Natural;
   begin
      while Cursor <= Text'Last
      loop
         Last := Cursor;

         if is_Word (Text (Cursor))
         then
            while         Last < Text'Last
                 and then is_Word (Text (Last + 1))
            loop
               Last := Last + 1;
            end loop;

            if Text (Cursor .. Last) = Word
            then
               return True;
            end if;

         elsif Text (Cursor) in '"' | '''
         then
            Last := literal_End (Text, From => Cursor);
         end if;

         Cursor := Last + 1;
      end loop;

      return False;
   end has_Code_Word;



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



   function is_Guarded (Text : in String) return Boolean
   is
      Plain : constant String := without_Comments (Text);

      Depth    : Natural := 0;
      Guard    : unbounded_String;     -- The macro of an '#ifndef' of no part, whose '#define' is awaited,
      Awaiting : Boolean := False;
      in_Guard : Boolean := False;     -- and whether the part which the latest line is within is a guard,
      Ended    : Boolean := False;     -- and whether such a part has ended, with no directive after it.
      First    : Positive := Plain'First;
      Last     : Natural;


      function guarded_Name (Directive : in String;   Rest : in String) return String
      --
      -- The macro of an '#ifndef X', '#if !defined X' or '#if !defined (X)', else "".
      --
      is
         Bare : unbounded_String;     -- The Rest less blanks.
      begin
         for Each of Rest
         loop
            if Each not in ' ' | ASCII.HT
            then
               append (Bare, Each);
            end if;
         end loop;

         declare
            B : constant String := to_String (Bare);
            N : constant String := (if    Directive = "ifndef"                                      then B
                                    elsif Directive = "if" and then Head (B, 9) = "!defined("
                                                           and then B (B'Last) = ')'               then B (B'First + 9 .. B'Last - 1)
                                    elsif Directive = "if" and then Head (B, 8) = "!defined"    then B (B'First + 8 .. B'Last)
                                    else                                                             "");
         begin
            return (if N /= "" and then (for all C of N => is_Word (C)) then N else "");
         end;
      end guarded_Name;

   begin
      while First <= Plain'Last
      loop
         Last := Index (Plain, [1 => ASCII.LF], From => First);
         Last := (if Last = 0 then Plain'Last else Last - 1);

         declare
            Line  : constant String  := Trim (Plain (First .. Last), ada.Strings.Both);
            Start : Positive;
            Stop  : Natural;
         begin
            if Line'Length > 1 and then Line (Line'First) = '#'
            then
               Start := Line'First + 1;

               while Start <= Line'Last and then Line (Start) in ' ' | ASCII.HT
               loop
                  Start := Start + 1;
               end loop;

               Stop := Start - 1;

               while Stop < Line'Last and then is_Word (Line (Stop + 1))
               loop
                  Stop := Stop + 1;
               end loop;

               declare
                  Directive : constant String := Line (Start .. Stop);
                  Rest      : constant String := Trim (Line (Stop + 1 .. Line'Last), ada.Strings.Both);
               begin
                  if Directive = "pragma" and then Head (Rest, 4) = "once"
                  then
                     return True;
                  end if;

                  if Awaiting
                  then
                     Awaiting := False;
                     in_Guard :=         Directive = "define"
                                 and then Head (Rest, length (Guard)) = Guard
                                 and then (   Rest'Length = length (Guard)
                                           or else not is_Word (Rest (Rest'First + length (Guard))));
                  end if;

                  if Directive in "if" | "ifdef" | "ifndef"
                  then
                     if Depth = 0
                     then
                        Ended    := False;
                        in_Guard := False;
                        Guard    := to_unbounded_String (guarded_Name (Directive, Rest));
                        Awaiting := Guard /= "";
                     end if;

                     Depth := Depth + 1;

                  elsif Directive = "endif"
                  then
                     if Depth > 0
                     then
                        Depth := Depth - 1;
                     end if;

                     if Depth = 0
                     then
                        Ended    := in_Guard;
                        in_Guard := False;
                     end if;

                  elsif Directive in "else" | "elif"
                  then
                     if Depth = 1
                     then
                        in_Guard := False;     -- As a guard has no other part.
                     end if;

                  elsif Depth = 0
                  then
                     Ended := False;     -- A directive after it.
                  end if;
               end;
            end if;
         end;

         First := Last + 2;
      end loop;

      return Ended;
   end is_Guarded;



   function Names_of (Text : in String) return Name_Set
   is
      Result : Name_Set;
      First  : Natural := 0;     -- Of the word being read, else 0.
   begin
      for Each in Text'Range
      loop
         if is_Word (Text (Each))
         then
            First := (if First = 0 then Each else First);

            if Each = Text'Last
            then
               Result.include (Text (First .. Each));
            end if;

         elsif First /= 0
         then
            Result.include (Text (First .. Each - 1));
            First := 0;
         end if;
      end loop;

      return Result;
   end Names_of;



   function compared_Pairs (Text : in String) return Name_Set
   --
   -- Of each comparison of two names with each other by '==' or '!=' in the Text, as of
   -- '__BYTE_ORDER == __BIG_ENDIAN', the two, with a blank between.
   --
   is
      Result : Name_Set;
      Each   : Natural := Text'First;


      function word_End (From : in Positive) return Natural     -- The last of the word which begins at From.
      is
         Last : Natural := From;
      begin
         while Last < Text'Last and then is_Word (Text (Last + 1))
         loop
            Last := Last + 1;
         end loop;

         return Last;
      end word_End;


      function after_Blanks (From : in Positive) return Positive     -- The first at From or after which is not a blank, else Text'Last + 1.
      is
         Next : Positive := From;
      begin
         while Next <= Text'Last and then Text (Next) in ' ' | ASCII.HT
         loop
            Next := Next + 1;
         end loop;

         return Next;
      end after_Blanks;

   begin
      while Each <= Text'Last
      loop
         if         is_Word (Text (Each))
           and then Text (Each) not in '0' .. '9'
         then
            declare
               Last : constant Positive := word_End (Each);
               Next : constant Positive := after_Blanks (Last + 1);
            begin
               if         Next + 1 <= Text'Last
                 and then Text (Next .. Next + 1) in "==" | "!="
               then
                  declare
                     Other : constant Positive := after_Blanks (Next + 2);
                  begin
                     if         Other <= Text'Last
                       and then is_Word (Text (Other))
                       and then Text (Other) not in '0' .. '9'
                     then
                        Result.include (Text (Each .. Last) & ' ' & Text (Other .. word_End (Other)));
                     end if;
                  end;
               end if;

               Each := Last + 1;
            end;

         elsif is_Word (Text (Each))     -- A number, as of '0x10'.
         then
            Each := word_End (Each) + 1;

         else
            Each := Each + 1;
         end if;
      end loop;

      return Result;
   end compared_Pairs;



   procedure add_Odd (Name : in String;   Where : in String;   To : in out Definition_Map)
   is
   begin
      if not To.contains (Name)
      then
         To.insert (Name, Where);

      elsif To (Name) /= Where
      then
         To.replace (Name, "");
      end if;
   end add_Odd;



   function may_See (Where : in String;   Ahead : in Name_Set;   Defined : in Name_Set) return Boolean
   is
      Bar  : Natural := Index (Where, "|");
      Next : Natural;
   begin
      if (for some Each of Names_of (Where (Where'First .. (if Bar = 0 then Where'Last else Bar - 1))) => Ahead.contains (Each))
      then
         return False;
      end if;

      while Bar /= 0
      loop
         Next := Index (Where, "|", From => Bar + 1);

         if (for all Each of Names_of (Where (Bar + 1 .. (if Next = 0 then Where'Last else Next - 1)))
             => not (Ahead.contains (Each) or else Defined.contains (Each)))
         then
            return False;
         end if;

         Bar := Next;
      end loop;

      return True;
   end may_See;



   -- The kinds of the pieces of code, as the odd_Names of a header are read by them.
   --
   type Piece_Kind is (Name,            -- An identifier, but a keyword,
                       Fundamental,     -- the keyword of a fundamental type ('int'),
                       Tag,             -- 'struct', 'union', 'enum' or 'class',
                       Declarer,        -- another which begins a declaration ('typedef', 'extern'),
                       Specifier,       -- one which may follow a type too ('static', 'constexpr'),
                       Typename,
                       Attribute,       -- one whose parentheses may follow parameters ('__attribute__', 'noexcept'),
                       Qualifier,       -- one which may follow them alone ('const', 'override'),
                       Operator,
                       Keyword,         -- any other of C, C++ or gcc,
                       Star,            -- a '*' or '&',
                       Scope,           -- a '::' or '~',
                       Closing,         -- a ')',
                       Ender,           -- a ';', '{' or '}',
                       Other);



   package Keywords
   --
   -- Those of C, C++ and gcc, by their kinds. The checks of the map are suppressed, as it is
   -- only read, and is looked up for each piece of each header, which its locks made 8% slower.
   --
   is
      function Kind_of (Word : in String) return Piece_Kind;     -- Name, of one which is none.
   end Keywords;



   package body Keywords
   is
      pragma Suppress (Container_Checks);

      package Kind_Maps is new ada.Containers.indefinite_hashed_Maps (Key_Type        => String,
                                                                      Element_Type    => Piece_Kind,
                                                                      Hash            => ada.Strings.Hash,
                                                                      equivalent_Keys => "=");


      function to_Keywords return Kind_Maps.Map
      is
         Result : Kind_Maps.Map;


         procedure add (Kind : in Piece_Kind;   Words : in String)
         --
         -- Those of the Words, between blanks.
         --
         is
         begin
            for Each of Names_of (Words)
            loop
               Result.insert (Each, Kind);
            end loop;
         end add;

      begin
         add (Fundamental, "void char short int long float double signed unsigned bool _Bool wchar_t char8_t char16_t char32_t");
         add (Tag,         "struct union enum class");
         add (Declarer,    "typedef extern template");
         add (Specifier,   "static inline virtual explicit friend constexpr");
         add (Typename,    "typename");
         add (Attribute,   "__attribute__ __attribute __declspec __asm__ __asm asm alignas noexcept throw");
         add (Qualifier,   "const volatile override final mutable");
         add (Operator,    "operator");
         add (Keyword,     "alignof auto break case catch concept consteval constinit const_cast continue co_await co_return co_yield"
                         & " decltype default delete do dynamic_cast else export false for goto if namespace new nullptr private"
                         & " protected public register reinterpret_cast requires restrict return sizeof static_assert static_cast"
                         & " switch this thread_local true try typeid using while"
                         & " __extension__ __inline __inline__ __restrict __restrict__ _Complex _Atomic _Noreturn _Thread_local"
                         & " __thread _Alignas _Alignof _Static_assert __typeof__ __typeof typeof __int128 __signed__ __const"
                         & " __volatile__ _Pragma __pragma");
         return Result;
      end to_Keywords;


      the_Keywords : constant Kind_Maps.Map := to_Keywords;


      function Kind_of (Word : in String) return Piece_Kind
      is
         Found : constant Kind_Maps.Cursor := the_Keywords.find (Word);
      begin
         return (if Kind_Maps.has_Element (Found) then Kind_Maps.Element (Found) else Name);
      end Kind_of;

   end Keywords;



   function called_Head (Definition : in String) return String
   --
   -- The name of a call which the body of the Definition, the rest of a '#define' with
   -- parameters, begins with, but one of its parameters or a keyword, else "": _CCCL_PRAGMA of
   -- 'THRUST_COMP_DEPR_IMPL(msg) _CCCL_PRAGMA(GCC warning #msg)'.
   --
   is
      First      : constant Positive := body_First (Definition);
      Parameters :          String renames Definition (Definition'First .. First - 1);
      Cursor     :          Positive := First;
      Last       :          Natural;
   begin
      while Cursor <= Definition'Last and then Definition (Cursor) in ' ' | ASCII.HT
      loop
         Cursor := Cursor + 1;
      end loop;

      if        Cursor > Definition'Last
        or else not is_Word (Definition (Cursor))
        or else Definition (Cursor) in '0' .. '9'
      then
         return "";
      end if;

      Last := Cursor;

      while Last < Definition'Last and then is_Word (Definition (Last + 1))
      loop
         Last := Last + 1;
      end loop;

      declare
         Head  : String renames Definition (Cursor .. Last);
         After : Positive := Last + 1;
      begin
         while After <= Definition'Last and then Definition (After) in ' ' | ASCII.HT
         loop
            After := After + 1;
         end loop;

         if         After <= Definition'Last
           and then Definition (After) = '('
           and then not has_Code_Word (Parameters (Index (Parameters & "(", "(") .. Parameters'Last), Head)
           and then Keywords.Kind_of (Head) = Name
         then
            return Head;
         end if;
      end;

      return "";
   end called_Head;



   name_Room : constant := 100;

   type a_Name is     -- Kept so, rather than in a string of the heap, as one is kept of each piece.
      record
         Text   : String (1 .. name_Room);
         Length : Natural := 0;
      end record;


   function Text_of (the_Name : in a_Name) return String
   is (the_Name.Text (1 .. the_Name.Length));



   function Scope_of (Spaces : in String) return String
   --
   -- The namespaces of the Spaces, each with a ';' after it, as C++ names them: 'clang::diag' of
   -- 'clang;diag;'. "" where one of them has no name, as an interface file can not open it.
   --
   is
      Result : unbounded_String;
      First  : Positive := Spaces'First;
      Last   : Natural;
   begin
      while First <= Spaces'Last
      loop
         Last := ada.Strings.fixed.Index (Spaces, ";", From => First);

         if Last = First     -- One with no name.
         then
            return "";
         end if;

         append (Result, (if Result = "" then "" else "::") & Spaces (First .. Last - 1));
         First := Last + 1;
      end loop;

      return to_String (Result);
   end Scope_of;



   body_Brace        : constant ada.Strings.maps.Character_Set := ada.Strings.maps.to_Set ('2');     -- That of the body of a function, in Braces,
   declaration_Brace : constant ada.Strings.maps.Character_Set := ada.Strings.maps.to_Set ("135");   -- and that of a declaration, as of a class or an enumeration,
   enumeration_Brace : constant Character                       := '3';                              -- and of these that of an enumeration,
   class_Brace       : constant Character                       := '5';                              -- and that of a structure, a union or a class by its head,
   namespace_Brace   : constant Character                       := '4';                              -- and that of a namespace.



   function Kind_of (Piece : in String) return Piece_Kind
   is
   begin
      if is_Word (Piece (Piece'First))
      then
         if ada.Characters.handling.is_Digit (Piece (Piece'First))
         then
            return Other;

         elsif Piece (Piece'First) in 'A' .. 'Z'     -- As no keyword is, and most names of a header are.
         then
            return Name;
         end if;

         return Keywords.Kind_of (Piece);

      elsif Piece in "*" | "&"       then   return Star;
      elsif Piece in "::" | "~"      then   return Scope;
      elsif Piece = ")"              then   return Closing;
      elsif Piece in ";" | "{" | "}" then   return Ender;
      else                                  return Other;
      end if;
   end Kind_of;



   function is_Keyword (Word : in String) return Boolean
   is (         Word'Length > 0
       and then is_Word (Word (Word'First))
       and then not ada.Characters.handling.is_Digit (Word (Word'First))
       and then Kind_of (Word) /= Name);



   function first_Word (Text : in String) return String
   --
   -- The identifier at the start of the Text, or "" where none is.
   --
   is
      Last : Natural := Text'First - 1;
   begin
      while Last < Text'Last and then is_Word (Text (Last + 1))
      loop
         Last := Last + 1;
      end loop;

      return Text (Text'First .. Last);
   end first_Word;



   function condition_Names (Condition : in String) return Name_Set
   --
   -- The names which the Condition, of an '#if', tests: not 'defined', nor a number, nor an
   -- operator of gcc's which asks of a header, an attribute or a builtin ('__has_include
   -- (<t.h>)'), nor what it asks of.
   --
   is
      Result : Name_Set;
      Each   : Natural := Condition'First;
      Asks   : Boolean := False;     -- Whether the latest word is such an operator,
      Depth  : Natural := 0;         -- and how deep in the parentheses of one the Condition is.
   begin
      while Each <= Condition'Last
      loop
         if is_Word (Condition (Each))
         then
            declare
               Word : constant String := first_Word (Condition (Each .. Condition'Last));
            begin
               Asks := Depth = 0 and then Word'Length > 6 and then Word (Word'First .. Word'First + 5) = "__has_";

               if         Depth = 0
                 and then not Asks
                 and then Word (Word'First) not in '0' .. '9'
                 and then Word /= "defined"
               then
                  Result.include (Word);
               end if;

               Each := Each + Word'Length;
            end;

         else
            if    Condition (Each) = '(' and then (Asks or else Depth > 0)
            then
               Depth := Depth + 1;

            elsif Condition (Each) = ')' and then Depth > 0
            then
               Depth := Depth - 1;
            end if;

            if Condition (Each) not in ' ' | HT
            then
               Asks := False;
            end if;

            Each := Each + 1;
         end if;
      end loop;

      return Result;
   end condition_Names;



   function called_Names_of (Condition : in String) return Name_Set
   --
   -- The names which the Condition, of an '#if', calls with arguments ('KERNEL_VERSION (2,5,45)'):
   -- not 'defined', nor an operator of gcc's ('__has_include (<t.h>)'), nor what it asks of.
   --
   is
      Result : Name_Set;
      Each   : Natural := Condition'First;
      Depth  : Natural := 0;     -- How deep in the parentheses of such an operator the Condition is.
   begin
      while Each <= Condition'Last
      loop
         if is_Word (Condition (Each))
         then
            declare
               Word : constant String  := first_Word (Condition (Each .. Condition'Last));
               Next :          Natural := Each + Word'Length;
            begin
               while Next <= Condition'Last and then Condition (Next) in ' ' | HT
               loop
                  Next := Next + 1;
               end loop;

               if         Next <= Condition'Last
                 and then Condition (Next) = '('
               then
                  if         Depth = 0
                    and then Word'Length > 6
                    and then Word (Word'First .. Word'First + 5) = "__has_"
                  then
                     Depth := 1;
                     Next  := Next + 1;

                  elsif         Depth = 0
                        and then Word (Word'First) not in '0' .. '9'
                        and then Word /= "defined"
                  then
                     Result.include (Word);
                  end if;
               end if;

               Each := Next;
            end;

         else
            if    Condition (Each) = '(' and then Depth > 0
            then
               Depth := Depth + 1;

            elsif Condition (Each) = ')' and then Depth > 0
            then
               Depth := Depth - 1;
            end if;

            Each := Each + 1;
         end if;
      end loop;

      return Result;
   end called_Names_of;



   procedure add_Tests (Condition : in     String;
                        Negated   : in out Name_Set;
                        Asserted  : in out Name_Set)
   --
   -- Adds the name of each 'defined' of the Condition to the Negated where it is after a '!',
   -- as '!defined (A)', else to the Asserted.
   --
   is
      Word  : constant String := "defined";
      First :          Natural := Index (Condition, Word);
   begin
      while First /= 0
      loop
         declare
            Before : constant Natural := Index (Condition (Condition'First .. First - 1), Blanks, Test  => ada.Strings.Outside,
                                                                                                Going => ada.Strings.Backward);
            Next   :          Natural := First + Word'Length;
         begin
            if         (First = Condition'First or else not is_Word (Condition (First - 1)))
              and then (Next > Condition'Last or else not is_Word (Condition (Next)))
            then
               while Next <= Condition'Last and then (Condition (Next) = '(' or else ada.Strings.maps.is_In (Condition (Next), Blanks))
               loop
                  Next := Next + 1;
               end loop;

               declare
                  Name : constant String := first_Word (Condition (Next .. Condition'Last));
               begin
                  if Name /= ""
                  then
                     if Before /= 0 and then Condition (Before) = '!'
                     then   Negated .include (Name);
                     else   Asserted.include (Name);
                     end if;
                  end if;
               end;
            end if;

            First := Index (Condition, Word, From => First + Word'Length);
         end;
      end loop;
   end add_Tests;



   function is_Bare (Condition : in String) return Boolean
   --
   -- Whether swig4ada is sure to see the part of an '#if' of the Condition where no macro is
   -- defined but its own ('SWIG', '__STDC__'), as as_Seen works it out: that of '#if 1', of
   -- '#if X == 0', and of boost's type_index.hpp's '(!defined (BOOST_NO_RTTI) && ...) ||
   -- defined (BOOST_MSVC)'.
   --
   is
      None : constant Known_Macros := (is_Whole => True,   others => <>);
   begin
      return doubtful_Parts ("#if " & Condition & LF & "x" & LF & "#endif" & LF, is_CPP => False,
                                                                                Ahead  => None) (2).Part = 0;
   end is_Bare;



   function may_be_Own (Condition : in String) return Boolean
   --
   -- Whether the Condition may test a macro of the library, which another header may define:
   -- where it calls a macro, as a name followed by a '(', but 'defined' (boost's
   -- '!BOOST_WORKAROUND (BOOST_MSVC, < 1800)', thrust's '!_CCCL_COMPILER (NVRTC)'), or names
   -- one which is not reserved, as a name which begins with a '_' is the compiler's or the
   -- platform's (boost's 'BOOST_MPL_CFG_GCC', which its config/gcc.hpp defines where __GNUC__
   -- is, but not php's '_WIN32' nor '__CYGWIN__').
   --
   is
      First : Natural := Condition'First;
   begin
      while First <= Condition'Last
      loop
         if         is_Word (Condition (First))
           and then (First = Condition'First or else not is_Word (Condition (First - 1)))
         then
            declare
               Last : Natural := First;
               Next : Natural;
            begin
               while Last < Condition'Last and then is_Word (Condition (Last + 1))
               loop
                  Last := Last + 1;
               end loop;

               Next := Last + 1;

               while Next <= Condition'Last and then Condition (Next) in ' ' | ASCII.HT
               loop
                  Next := Next + 1;
               end loop;

               if         Condition (First .. Last) /= "defined"
                 and then not (Condition (First) in '0' .. '9')
                 and then (   (Next <= Condition'Last and then Condition (Next) = '(')
                           or Condition (First) /= '_')
               then
                  return True;
               end if;

               First := Last + 1;
            end;
         else
            First := First + 1;
         end if;
      end loop;

      return False;
   end may_be_Own;



   function to_Header (Text : in String) return Item
   is
      Result : Item;

      -- Of each conditional part which the line is in, the macros which it tests the definition
      -- of, in its '#if' and '#elif's, and whether the line is in its '#else' (erring_Names),
      -- and every name which they test (erring_Tests).
      --
      type Tests is
         record
            Negated  : Name_Set;     -- As of '#ifndef A' and '!defined (A)',
            Asserted : Name_Set;     -- and of '#ifdef A' and 'defined (A)'.
            in_Else  : Boolean := False;
            Named    : Name_Set;
         end record;

      package Tests_Vectors is new ada.Containers.Vectors (Positive, Tests);

      the_Tests : Tests_Vectors.Vector;
      the_Line  : Positive := 1;     -- The number of that being read.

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

      -- The condition of each part ('(A == 1)', 'defined (A)'), and those of the parts of its
      -- '#if' ahead of it, each negated, between '&&' (value_Condition).
      --
      the_Tested : Macro_Vectors.Vector;
      the_Priors : Macro_Vectors.Vector;

      -- The macros which the header has defined, and not undefined since, in the parts which the
      -- latest line is within, each with the number of the first include after its definition,
      -- and the names of those defined in each part, each after a blank, by its depth, where that
      -- of the header outside any part is 0. A definition in a part which has ended, or in one
      -- before an '#elif' or '#else', is forgotten, as it may not have been made; but not that
      -- of the macro which but whether it is not defined decides the part of, as of '#ifndef A',
      -- or the '#else' of '#ifdef A', which is defined after it either way: cogl.h defines
      -- __COGL_H_INSIDE__ within '#ifndef __COGL_H_INSIDE__', ahead of including the headers
      -- which are an '#error' without it. It is kept in the part around.
      --
      type open_Definition is
         record
            Text  : unbounded_String;
            Since : Positive;
         end record;

      package open_Definition_Maps is new ada.Containers.indefinite_ordered_Maps (String, open_Definition);
      package Names_Vectors        is new ada.Containers.Vectors (Natural, unbounded_String);

      Defined    : open_Definition_Maps.Map;
      Defined_in : Names_Vectors.Vector := [null_unbounded_String];

      -- The macros which the header defines as something, outside any doubtful part, so that
      -- swig4ada may see that definition.
      --
      seen_Bodies : Name_Set;


      generic
         with procedure take (Name : in String);
      procedure for_each (Names : in String);
      --
      -- Takes each of the Names, which are between blanks.

      procedure for_each (Names : in String)
      is
         First : Positive := Names'First;
      begin
         for Each in Names'Range
         loop
            if Names (Each) = ' '
            then
               if Each > First
               then
                  take (Names (First .. Each - 1));
               end if;

               First := Each + 1;
            end if;
         end loop;

         if First <= Names'Last
         then
            take (Names (First .. Names'Last));
         end if;
      end for_each;


      procedure forget (Name : in String)
      --
      -- Ends the definition of the macro of the Name, which is given to the includes since it.
      --
      is
         Cursor : open_Definition_Maps.Cursor := Defined.find (Name);
      begin
         if open_Definition_Maps.has_Element (Cursor)
         then
            declare
               the_Definition : constant open_Definition := open_Definition_Maps.Element (Cursor);
            begin
               if the_Definition.Since <= Result.Includes.last_Index
               then
                  if not Result.given_Definitions.contains (Name)
                  then
                     Result.given_Definitions.insert (Name, given_Definition_Vectors.Empty_Vector);
                  end if;

                  Result.given_Definitions (Name).append (given_Definition' (Text  => the_Definition.Text,
                                                                             First => the_Definition.Since,
                                                                             Last  => Result.Includes.last_Index));
               end if;
            end;

            Defined.delete (Cursor);
         end if;
      end forget;


      procedure forget_Part
      --
      -- Forgets the definitions of the latest part.
      --
      is
         procedure forget_All is new for_each (forget);
      begin
         forget_All (to_String (Defined_in (Defined_in.last_Index)));
         Defined_in (Defined_in.last_Index) := null_unbounded_String;
      end forget_Part;


      -- The names which the condition of each part which the latest line is within tests, with
      -- those of the '#elif's before it, each after a blank, and whether they have been taken for
      -- 'deciding_Names' since they last changed.
      --
      package Boolean_Vectors is new ada.Containers.Vectors (Natural, Boolean);     -- As 'part_Names', from 0.

      part_Names : Names_Vectors.Vector;
      Decided    : Boolean_Vectors.Vector;


      procedure take_Deciding (Name : in String)
      is
      begin
         Result.deciding_Names.include (Name);
      end take_Deciding;

      procedure take_all_Deciding is new for_each (take_Deciding);


      procedure decide
      --
      -- The latest line is more than an include, so the conditions of the parts which it is
      -- within decide whether it is seen. Those of a part which has been taken are, and so are
      -- those of the parts outside it.
      --
      is
      begin
         for Each in reverse Decided.first_Index .. Decided.last_Index
         loop
            exit when Decided (Each);

            take_all_Deciding (to_String (part_Names (Each)));
            Decided (Each) := True;
         end loop;
      end decide;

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

      -- The braces which the latest piece is within, each as '1' where it is of a declaration, as
      -- '3' where that is an enumeration, as '5' where that is a structure, a union or a class by
      -- its head, whose name class_Names has, as '2' where it is of the body of a function, as '4'
      -- where it is of a namespace, whose name Spaces has, else as '0', as of 'extern "C"'. Those
      -- of the body of a '#define' are not counted, as the macro may be used anywhere. Each part
      -- of an '#if' begins with the braces which it began with, and they are those which its first
      -- part ended with after its '#endif', as each part is but one way to write the same.
      --
      Braces          : unbounded_String;

      -- Of the head of a structure, a union or a class, from its word outside the parameters of
      -- a template ('template <class T>') and parentheses to its '{' or ';', its name: the last
      -- identifier ahead of its ':' or '<', outside parentheses ('class EXPORT C final : public B
      -- {', 'struct S<T *> {'), which a name at the start of the declaration of a member is where
      -- it is a constructor.
      --
      template_Word   : Boolean := False;          -- The latest piece is 'template',
      template_Angles : Natural := 0;              -- how many of the '<' of its parameters are open,
      class_Head      : Boolean := False;          -- whether the latest piece is within the head,
      head_Done       : Boolean := False;          -- whether its ':' or '<' has come,
      head_Name       : a_Name;                    -- and the latest identifier ahead of that.

      package Name_Vectors is new ada.Containers.Vectors (Positive, a_Name);

      class_Names     : Name_Vectors.Vector;       -- Of each of the Braces which is a class's, in turn, its name, kept so, as a
                                                   -- string of the heap of each made the reading of TensorFlow's headers longer.

      function the_Class return Natural     -- That of the class whose braces the latest piece is directly within, if it has a name, else 0.
      is
      begin
         if        length (Braces) = 0
           or else Element (Braces, length (Braces)) /= class_Brace
         then
            return 0;
         end if;

         declare
            Count : constant Natural := ada.Strings.unbounded.Count (Braces, [1 => class_Brace]);
         begin
            return (if Count <= Natural (class_Names.Length) and then class_Names.Element (Count).Length > 0 then Count else 0);
         end;
      end the_Class;


      function is_Class_Name (the_Name : in a_Name) return Boolean     -- Whether it is that of the class, as a constructor's.
      is
         Class : constant Natural := the_Class;
      begin
         if Class = 0
         then
            return False;
         end if;

         declare
            Named : constant a_Name := class_Names.Element (Class);
         begin
            return     Named.Length = the_Name.Length
              and then Named.Text (1 .. Named.Length) = the_Name.Text (1 .. the_Name.Length);
         end;
      end is_Class_Name;
      Spaces          : unbounded_String;     -- The name of each namespace of the Braces, each with a ';' after it ('clang;diag;').
      space_Name      : unbounded_String;     -- That of the namespace whose name is being read, as 'a::b' of 'namespace a::b {',
      odd_Space       : Boolean := False;     -- and whether it has more than names and '::', as an attribute, or a macro of one.
      in_Namespace    : Boolean := False;     -- From the word 'namespace' to its '{' or ';'.
      in_Definition   : Boolean := False;     -- Where the body of a '#define' is read.

      package Braces_Vectors is new ada.Containers.Vectors (Positive, unbounded_String);

      type Opener is     -- A parenthesis, for the odd_Names.
         record
            Kind       : Piece_Kind;     -- Of the piece ahead of it, or Attribute for a macro's which is no parameters,
            was_After  : Boolean;        -- whether it came after_Parameters,
            of_Macro   : Boolean;        -- whether it opens the arguments of a macro used at the start of a declaration, or after another,
            is_Empty   : Boolean := True;      -- and of what is within it, outside those within it, whether it is nothing,
            Declares   : Boolean := False;     -- or declares, as parameters do, by a '*' or '&', a fundamental type, a tag, a qualifier, two
            after_Name : Boolean := False;     -- names in a row or a '...' (not the arguments of a macro, as '(2, 3)' or '(free, 1)'), and
            after_Dot  : Boolean := False;     -- whether the latest piece of it is a name, or a '.'.
         end record;

      package Opener_Vectors is new ada.Containers.Vectors (Positive, Opener);

      if_Braces    : Braces_Vectors.Vector;     -- Of each part which the latest line is within, those at its '#if',
      first_Braces : Braces_Vectors.Vector;     -- and those which its first part ended with, once that has,
      if_Spaces    : Braces_Vectors.Vector;     -- and the Spaces of each.
      first_Spaces : Braces_Vectors.Vector;
      has_Ended    : Boolean_Vectors.Vector;    -- Whether it has,
      was_Likely   : Boolean_Vectors.Vector;    -- and whether a part of it was taken for one which swig4ada sees, after which none is,
      has_Elifs    : Boolean_Vectors.Vector;    -- and whether it has an '#elif',
      is_Hidden    : Boolean_Vectors.Vector;    -- and whether the part is one which no reader sees (hides_Part).

      -- Of each '#if' which the latest line is within, the macros which each of its parts so far
      -- has defined, and not undefined, by its end, each with the definition of the part which
      -- is taken for seen, if that has ended. Where its last part is an '#else', one of its parts
      -- is made, so each is defined after its '#endif' either way, as that part defines it (an
      -- '#else' is taken for seen where no part ahead of it is): boost fusion's vector.hpp defines
      -- BOOST_FUSION_VECTOR_CTOR_HELPER in both parts of '#if BOOST_WORKAROUND (BOOST_MSVC, <=
      -- 1600)', ahead of its include of the file which uses it. So too where the parts are for
      -- C++ alone and for C (of '#ifdef __cplusplus', with no '#elif', after which a part is for
      -- C but in name), whose directives the first is read for but by the names which it defines
      -- (CPP_Defined), so that the definition is that for C, and is sure where the '#if' is:
      -- itclInt.h defines MODULE_SCOPE as 'extern "C"' within '#ifdef __cplusplus' and as
      -- 'extern' in its '#else', ahead of including itclMigrate2TclCore.h, which declares its
      -- functions by it, at which swig4ada stopped, as it read that header first.
      --
      type common_Definition is
         record
            Text    : unbounded_String;
            is_Seen : Boolean;     -- Whether it is of the part which is taken for seen.
         end record;

      package common_Maps    is new ada.Containers.indefinite_ordered_Maps (String, common_Definition);
      package common_Vectors is new ada.Containers.Vectors (Positive, common_Maps.Map, common_Maps."=");

      every_Part  : common_Vectors.Vector;
      CPP_Defined : Names_Vectors.Vector := [null_unbounded_String];     -- Of each part which the latest line is within, where it is for C++ alone, the macros which it defines.


      procedure note_Common
      --
      -- Notes in every_Part the macros which the part which ends has defined, and not undefined,
      -- which each part of its '#if' before it has too.
      --
      is
         Kept    : common_Maps.Map;
         is_Seen : constant Boolean :=         the_Conditions.last_Element = Likely                                    -- As one for C++ alone is read
                                       or else (the_Conditions.last_Element = for_C and then not has_Elifs.last_Element);     -- but for its names.
         Before  : common_Maps.Map renames every_Part (every_Part.last_Index);

         procedure take (Name : in String)
         is
            Cursor : constant open_Definition_Maps.Cursor := Defined.find (Name);
         begin
            if         open_Definition_Maps.has_Element (Cursor)     -- Not undefined since.
              and then not Kept.contains (Name)                       -- Not one which it defines again.
            then
               declare
                  Text : constant unbounded_String := open_Definition_Maps.Element (Cursor).Text;
               begin
                  if not has_Ended.last_Element     -- Its first part.
                  then
                     Kept.insert (Name, (Text, is_Seen));

                  elsif Before.contains (Name)
                  then
                     Kept.insert (Name, (if is_Seen then (Text, is_Seen => True) else Before (Name)));
                  end if;
               end;
            end if;
         end take;

         procedure take_of_CPP (Name : in String)     -- One which a part for C++ alone defines, whose definition is not read.
         is
         begin
            if not Kept.contains (Name)
            then
               if not has_Ended.last_Element
               then
                  Kept.insert (Name, (Text => null_unbounded_String, is_Seen => False));

               elsif Before.contains (Name)
               then
                  Kept.insert (Name, Before (Name));
               end if;
            end if;
         end take_of_CPP;

         procedure take_All     is new for_each (take);
         procedure take_All_CPP is new for_each (take_of_CPP);
      begin
         take_All     (to_String (Defined_in  (Defined_in .last_Index)));
         take_All_CPP (to_String (CPP_Defined (CPP_Defined.last_Index)));
         Before := Kept;
      end note_Common;

      -- The declarations, by the semicolons which end them.
      --
      package Count_Vectors is new ada.Containers.Vectors (Positive, Natural);

      declaration_Count : Natural := 0;
      prior_Counts      : Count_Vectors.Vector;     -- Of those before each include.

      has_Undefines : Boolean := False;     -- It has an '#undef',
      has_More      : Boolean := False;     -- and code, or a '#define' or an include.

      package Text_Vectors is new ada.Containers.indefinite_Vectors (Positive, String);

      the_Bodies : Text_Vectors.Vector;     -- The rest of each '#define' with a body, for expand_Bodies.


      function is_Within (the_Condition : in Condition) return Boolean
      is (for some Each of the_Conditions => Each = the_Condition);


      function is_Reached (Name : in String) return Boolean
      --
      -- Whether the code so far names the macro of the Name, or a macro whose body names it, and
      -- so on, as tk.h has its EXTERN, whose body names tcl.h's TCL_STORAGE_CLASS, ahead of its
      -- '#undef' and '#define' of that at its end (borrowed_Names). Of at most a few macros, as
      -- each is looked for in every body so far.
      --
      is
         most_Users : constant := 20;

         function is_Code (Each : in String) return Boolean
         is (         Result.Names.contains (Each)
             and then not Result.body_Names .contains (Each)
             and then not Result.inner_Names.contains (Each));

         Queue : Text_Vectors.Vector;
         Next  : Positive := 1;
      begin
         if not Result.Names.contains (Name)     -- Named nowhere so far.
         then
            return False;

         elsif is_Code (Name)
         then
            return True;
         end if;

         Queue.append (Name);

         while         Next <= Queue.last_Index
              and then Queue.last_Index <= most_Users
         loop
            for Definition of the_Bodies
            loop
               declare
                  Last : Natural := Definition'First - 1;
               begin
                  while Last < Definition'Last and then is_Word (Definition (Last + 1))
                  loop
                     Last := Last + 1;
                  end loop;

                  declare
                     User : String renames Definition (Definition'First .. Last);
                  begin
                     if         not Queue.contains (User)
                       and then has_Code_Word (Definition (body_First (Definition) .. Definition'Last), Queue (Next))
                     then
                        if is_Code (User)
                        then
                           return True;
                        end if;

                        Queue.append (User);
                     end if;
                  end;
               end;
            end loop;

            Next := Next + 1;
         end loop;

         return False;
      end is_Reached;


      function tested_Macro (Directive : in String;   Rest : in String) return String
      --
      -- The macro which the condition of an '#if', '#ifdef' or '#ifndef' turns on, where it is
      -- but whether that is defined, else "". Of one which is but whether any of several is
      -- defined, as mbedtls's build_info.h has 'defined (A) || defined (B)' around an include,
      -- they are each after a blank but the first.
      --
      is
         function is_Name (Text : in String) return Boolean
         is (Text /= "" and then (for all Each of Text => is_Word (Each)));


         function defined_Name (Term : in String) return String
         --
         -- The name of 'defined NAME' or 'defined (NAME)', else "".
         --
         is
            Defined : constant String := trim (Term, Blanks, Blanks);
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
         end defined_Name;

      begin
         if Directive in "ifdef" | "ifndef"
         then
            return (if is_Name (Rest) then Rest else "");
         end if;

         if Rest /= "" and then Rest (Rest'First) = '!'
         then
            return defined_Name (Rest (Rest'First + 1 .. Rest'Last));
         end if;

         declare
            Result : unbounded_String;
            First  : Positive := Rest'First;
            Bar    : Natural;
         begin
            loop
               Bar := Index (Rest, "||", From => First);

               declare
                  Name : constant String := defined_Name (Rest (First .. (if Bar = 0 then Rest'Last else Bar - 1)));
               begin
                  if Name = ""
                  then
                     return "";
                  end if;

                  append (Result, (if Result = "" then "" else " ") & Name);
               end;

               exit when Bar = 0;
               First := Bar + 2;
            end loop;

            return to_String (Result);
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


      function value_Condition return String
      --
      -- Of the parts which the line is within that are doubtful, or for C++ alone or for C, the
      -- conditions, each with those of the parts ahead of it negated, between '&&', where more
      -- than whether a macro is defined (needed_Macro) decides them, else "": Qt's qglobal.h
      -- includes qflags.h and the like within '#if defined(__cplusplus)', which a draft of C++
      -- follows, as g++ reads them, and a part within such a part has the conditions of both.
      --
      is
         Result   : unbounded_String;
         by_Value : Boolean := False;
      begin
         for Each in the_Conditions.first_Index .. the_Conditions.last_Index
         loop
            if the_Conditions (Each) in Doubtful | for_CPP | for_C
            then
               if        the_Conditions (Each) /= Doubtful
                 or else the_Macros (Each)     =  ""
               then
                  by_Value := True;
               end if;

               declare
                  Part : constant unbounded_String := the_Priors (Each)
                                                      & (if the_Priors (Each) = "" or else the_Tested (Each) = "" then "" else " && ")
                                                      & the_Tested (Each);
               begin
                  if Part /= ""
                  then
                     append (Result, (if Result = "" then "" else " && ") & Part);
                  end if;
               end;
            end if;
         end loop;

         return (if by_Value then to_String (Result) else "");
      end value_Condition;


      function prior_Condition return String
      --
      -- Of the parts which the line is within that are taken for ones which swig4ada sees, after
      -- other parts of their '#if' (an '#elif' or '#else'), the conditions, each with those of
      -- the parts ahead of it negated, between '&&', else "".
      --
      is
         Result : unbounded_String;
      begin
         for Each in the_Conditions.first_Index .. the_Conditions.last_Index
         loop
            if         the_Conditions (Each) = Likely
              and then the_Priors (Each)     /= ""
            then
               append (Result,   (if Result = "" then "" else " && ")
                               & the_Priors (Each)
                               & (if the_Tested (Each) = "" then "" else " && " & to_String (the_Tested (Each))));
            end if;
         end loop;

         return to_String (Result);
      end prior_Condition;


      function hidden_By (but_Of : in String := "") return String
      --
      -- The macros of the likely parts which the line is within, whose definition hides it, as
      -- that of '#ifndef FOO', or of the '#else' of '#ifdef FOO', each after a blank, but that of
      -- a part which tests but_Of alone, as a guard does the macro which it defines; and a '?'
      -- for each whose condition is more than whether macros are defined (is_Plain), as boost's
      -- '#if !defined (BOOST_MPL_CFG_NO_FULL_LAMBDA_SUPPORT) && (defined (...) || ...)'.
      --
      is
         Result : unbounded_String;
      begin
         for Each in the_Conditions.first_Index .. the_Conditions.last_Index
         loop
            if         the_Conditions (Each) = Likely
              and then the_Macros (Each)     /= but_Of
            then
               append (Result, " " & (if the_Macros (Each) = "" then to_unbounded_String ("?")     -- As the part is seen only where it is not defined.
                                                                else the_Macros (Each)));
            end if;
         end loop;

         return to_String (Result);
      end hidden_By;


      function hides_Part return Boolean
      --
      -- Whether the latest part, which is likely, is one which no reader sees, as the header
      -- has defined its macro by then, outside any doubtful part, and not undefined it, as of
      -- '#ifndef FOO', or of the '#else' of '#ifdef FOO' (hidden_By): boost geometry's
      -- promote_integral.hpp defines BOOST_GEOMETRY_NO_MULTIPRECISION_INTEGER, and then includes
      -- multiprecision's cpp_int.hpp within '#if !defined(BOOST_GEOMETRY_NO_MULTIPRECISION_INTEGER)',
      -- which a draft followed, as the part, which begins with a '!', is taken for one which
      -- swig4ada sees, so that the wrapper used the 'boost::multiprecision' which g++ does not see.
      -- A definition within likely parts which may hide it counts only where the latest part is
      -- within each of them too (by their macros), as that is within the header's guard.
      --
      is
         Macro     : constant String := to_String (the_Macros.last_Element);
         Enclosing : unbounded_String;     -- The macros of the likely parts which the latest is within, each after a blank.
      begin
         if        the_Conditions.last_Element /= Likely
           or else Macro = ""
           or else Index (Macro, " ") /= 0
           or else not Result.sure_Macros.contains (Macro)
         then
            return False;

         elsif not Result.sure_Hiding.contains (Macro)
         then
            return True;
         end if;

         for Each in the_Conditions.first_Index .. the_Conditions.last_Index - 1
         loop
            if         the_Conditions (Each) = Likely
              and then the_Macros (Each)     /= ""
            then
               append (Enclosing, " " & the_Macros (Each));
            end if;
         end loop;

         append (Enclosing, " ");

         declare
            Hiding : constant String  := Result.sure_Hiding (Macro) & " ";
            First  :          Natural := Hiding'First;
            Last   :          Natural;
         begin
            loop
               while First <= Hiding'Last and then Hiding (First) = ' '
               loop
                  First := First + 1;
               end loop;

               exit when First > Hiding'Last;
               Last := Index (Hiding, " ", From => First) - 1;

               if Index (Enclosing, " " & Hiding (First .. Last) & " ") = 0     -- As of a '?', which a part of more than a macro has.
               then
                  return False;
               end if;

               First := Last + 1;
            end loop;
         end;

         return True;
      end hides_Part;


      -- The latest pieces of the code, but those of the bodies of macros, for its odd_Names:
      -- their kinds, and the names of the latest two.
      --
      code_Earlier     : Piece_Kind := Ender;
      code_Prior       : Piece_Kind := Ender;
      code_Latest      : Piece_Kind := Ender;
      prior_Name       : a_Name;
      latest_Name      : a_Name;
      prior_Part       : Positive := 1;             -- Of part_Macros, those of the parts which they are within,
      latest_Part      : Positive := 1;
      pending_Part     : Positive := 1;             -- and that of the Pending.
      Openers          : Opener_Vectors.Vector;     -- Of each parenthesis which the latest piece is within.
      in_Arguments     : Natural := 0;              -- How many of them open the arguments of a macro.
      in_Operator      : Boolean := False;          -- The latest pieces are the name of an operator, as 'operator ==' or 'operator ()'.
      after_Parameters : Boolean := False;          -- The latest pieces are the ')' of parameters, and what may follow it,
      Pending          : unbounded_String;          -- and the name of those which is odd where the declaration ends after it,
      pending_Called   : unbounded_String;          -- or such a name followed by its arguments ('f (x) G_GNUC_PRINTF (1, 2);'), one of the
      called_Pending   : Positive := 1;             -- called_Names where the declaration ends after its ')', the part of it,
      called_Depth     : Natural  := 0;             -- how many of the Openers its '(' made,
      called_Ended     : Boolean  := False;         -- and whether its ')' is the latest piece; only where it follows the ')' or 'const' of parentheses
      pending_Direct   : Boolean  := False;         -- which declare, or are empty, and its own arguments do not, as else it may be a function after a
      closed_Declares  : Boolean  := False;         -- macro ('M (x, "y") f (T *p);', curl's CURL_DEPRECATED); and whether those of the latest ')' so are.
      opens_Body       : Boolean := False;          -- The latest is the '{' of the body of a function.
      Suspect          : a_Name;                    -- A name ahead of a specifier, as 'GPR_INLINE inline T f ()' or 'iterator constexpr f ()',
      suspect_Part     : Positive := 1;
      suspect_Names    : Natural  := 0;             -- and how many have followed it, which is odd where they are two.
      scoped_Lead      : a_Name;                    -- The name ahead of a qualified name which follows it ('GLIBMM_API std::string f'),
      scoped_Part      : Positive := 1;             -- the part of it,
      in_Scoped        : Boolean  := False;         -- and whether the latest pieces are the parts of that qualified name.
      latest_Separates : Boolean  := False;         -- The latest piece is a ',' or a '{', which an enumerator may follow,
      prior_Separates  : Boolean  := False;         -- and the one ahead of it.
      is_Called        : Boolean  := False;         -- The latest is a '(' which opens the arguments of a macro used at the start of a
      called_Name      : a_Name;                    -- declaration, outside a class, and the name ahead of it, which is one of the
      called_Part      : Positive := 1;             -- called_Names unless a '*' or '&' follows.

      -- Of a name which follows another, or a ')', outside a class, and is followed by a '('
      -- ('A B (x)'), which is one of the called_Names where its ')' is followed by the start of a
      -- declaration, rather than by what may follow parameters, as of 'G_BEGIN_DECLS
      -- ADW_AVAILABLE_IN_ALL G_DECLARE_FINAL_TYPE (...)', but not 'EXPORT (int) f (void);': from
      -- that '(' (Opened) to its ')' (Closed), and the name after it (after_Name). The name ahead
      -- of it is then one of the odd_Names, as only a macro may be ahead of a macro's declaration.
      --
      type Call_State is (None, Opened, Closed, after_Name);

      maybe_Called : Call_State := None;

      -- Of an alias with a name between its own and its '=' ('using T A = U;', 'using T A (x) =
      -- U;'), where only an attribute may be, which is one of the attribute_Names: after 'using',
      -- after its name, after the name which follows that, within the arguments of that, and after
      -- them.
      --
      type Alias_State is (None, after_Using, after_Alias, after_Name, within_Arguments, after_Arguments);

      the_Alias   : Alias_State := None;
      alias_Name  : unbounded_String;
      alias_Part  : Positive    := 1;
      alias_Depth : Natural     := 0;     -- Of the parentheses of its arguments.

      -- Of a name with arguments which begins those of a template, whose ')' is followed by a
      -- '*' ('absl::StatusOr<STACK_OF (X509) *>', of OpenSSL's '#define STACK_OF(type) struct
      -- stack_st_##type'), which is one of the called_Names, as only a macro may be there, as no
      -- '*' follows the parameters of the type of a function ('std::function<Status (int)>'),
      -- though a '&' may ('move_only_function<R (Args...) &>'): after the '<' which follows a
      -- name, after the name which follows that, within its arguments, and after them.
      --
      type Angle_State is (None, after_Angle, after_Name, within_Arguments, after_Arguments);

      the_Angle   : Angle_State := None;
      angle_Name  : unbounded_String;
      angle_Part  : Positive    := 1;
      angle_Depth : Natural     := 0;     -- Of the parentheses of its arguments.
      maybe_Name   : a_Name;
      maybe_Part   : Positive   := 1;
      maybe_Prior  : a_Name;                -- The name ahead of it, if any,
      before_Part  : Positive   := 1;       -- and the part of that,
      maybe_Templated : Boolean := False;   -- and whether it follows the parameters of a template, as 'template <typename T> M (x) operator*= (...)',
      maybe_Member    : Boolean := False;   -- or begins the declaration of a member, as 'Q_DECLARE_PRIVATE (Options) const QScopedPointer<P> d;'.

      -- Of a name at the start of the declaration of a member of a class, which a name with
      -- arguments may be, which is one of the called_Names where its ')' is followed by what can
      -- not follow a constructor's, as a type, a qualifier, an access specifier or the class's
      -- '}' (maybe_Called): AdwaitaQt's adwaita.h has 'private: Q_DECLARE_PRIVATE (StyleOptions)
      -- const QScopedPointer<StyleOptionsPrivate> d_ptr;', of Qt's qglobal.h.
      --
      latest_Access : Boolean := False;   -- The latest piece is 'public', 'private' or 'protected',
      after_Access  : Boolean := False;   -- whether it is the ':' which follows such,
      member_Named  : Boolean := False;   -- and whether it is a name at the start of the declaration of a member.

      -- Of a name alone on its line at the start of the declaration of a member of a class, which
      -- is one of the odd_Names, as only a macro may be there, and the piece after it begins the
      -- declaration of a member: Qt's Q_OBJECT and Q_GADGET, which KDE's headers, and Qt's own
      -- modules but QtCore, have of another library ahead of 'public:' or 'Q_PROPERTY (...)'. So
      -- is a name between an access specifier and its ':', and one alone ahead of a ':' at the
      -- start of such a declaration, as Qt's 'public Q_SLOTS:' and 'Q_SIGNALS:'.
      --
      lone_Name    : a_Name;
      lone_Part    : Positive := 1;
      lone_Line    : Natural  := 0;       -- Its line, else 0,
      piece_Line   : Natural  := 0;       -- and that of the latest piece,
      after_Lone   : Boolean  := False;   -- and whether the latest piece is the first after such a name.
      prior_Access : Boolean  := False;   -- Whether the piece ahead of the latest is 'public', 'private' or 'protected'.

      -- Of the parameters of a template, which a name with arguments may follow, which is one of
      -- the called_Names where its ')' is followed by the start of a declaration (maybe_Called),
      -- within a class too, as a constructor's ')' is not ('template <class U> C (U u) : ...'):
      -- 2geom's pathvector.h has 'template <typename T> BOOST_CONCEPT_REQUIRES (((TransformConcept<T>)),
      -- (PathVector &)) operator*= (T const &t)', of boost's concept/requires.hpp.
      --
      latest_Template : Boolean := False;   -- The latest piece is 'template',
      template_Depth  : Natural := 0;       -- how many of the '<' of its parameters are open,
      after_Template  : Boolean := False;   -- whether the latest piece is the '>' which closes them,
      template_Named  : Boolean := False;   -- and whether it is a name which follows that.

      part_Macros : Macro_Vectors.Vector := Macro_Vectors.to_Vector (null_unbounded_String, Length => 1);     -- Of each part begun, in turn (odd_Names),
      the_Part    : Positive             := 1;                                                                 -- and the latest.


      function needed_By return String
      --
      -- Of each doubtful part which the line is within, whose condition is but whether macros are
      -- defined, those any of whose definition it needs, after a '|', each after a blank, as of
      -- '#ifdef _MSC_VER' (" | _MSC_VER"), or of '#if defined (A) || defined (B)' (" | A B").
      --
      is
         Result : unbounded_String;
      begin
         for Each in the_Conditions.first_Index .. the_Conditions.last_Index
         loop
            if         the_Conditions (Each) = Doubtful
              and then the_Macros (Each)     /= ""
            then
               append (Result, " | " & the_Macros (Each));
            end if;
         end loop;

         return to_String (Result);
      end needed_By;


      procedure begin_Part
      --
      -- Notes the macros which hide the part which the lines after a directive of a condition are
      -- within (hidden_By), and those which it needs (needed_By), as a name is taken for odd at a
      -- piece after it, which may be outside.
      --
      is
      begin
         part_Macros.append (to_unbounded_String (hidden_By & needed_By));
         the_Part := part_Macros.last_Index;
      end begin_Part;


      function Macros_of (First, Last : in Positive) return String     -- Of names within the parts First and Last, but none where they differ.
      is (if First = Last then to_String (part_Macros (First)) else "");


      procedure take_Maybe
      --
      -- Takes the name which may be one of the called_Names for one.
      --
      is
      begin
         add_Odd (Text_of (maybe_Name), Macros_of (maybe_Part, maybe_Part), To => Result.called_Names);

         if maybe_Prior.Length > 0
         then
            add_Odd (Text_of (maybe_Prior), Macros_of (before_Part, before_Part), To => Result.odd_Names);
         end if;

         maybe_Called    := None;
         maybe_Templated := False;
         maybe_Member    := False;
      end take_Maybe;


      procedure note_Odd (Piece : in String)
      --
      -- Takes the Piece of code as the latest, with the odd_Names which it shows: a name where C or
      -- C++ has none, as one which follows the ')' of parameters where the declaration ends after it
      -- ('f (void) G_GNUC_PURE;', the last of 'f (void) A B;'), but not where more follows, as after
      -- a macro which is used without a ';' ('M (x) Type f ();'), one which comes ahead of a keyword
      -- which begins a declaration ('__BEGIN_DECLS struct', 'H5_DLLVAR bool'), or of 'static',
      -- 'inline' and the like where a type and a name follow them ('GPR_INLINE inline T f', not
      -- 'iterator constexpr operator-', as they may follow a type), or which follows 'class' and
      -- comes ahead of another name and of the class's '{' or ':' ('class H5CPP_DLL D :'), or of a
      -- '(' ('struct ABSL_DEPRECATED ("...") TimeConversion {'), whose parentheses are no parameters;
      -- and the odd_Groups, of which one must be a macro: three names in a row ('UPB_INLINE size_t
      -- f', 'size_t DNNL_API f', 'string_view s ABSL_ATTRIBUTE_LIFETIME_BOUND'), two which follow a
      -- fundamental type, or a '*' or '&' ('int ZEXPORT f', 'T& arg ABSL_ATTRIBUTE_LIFETIME_BOUND'),
      -- or two ahead of a '*' or '&' ('CURL_EXTERN CURL *f', 'UPB_INLINE const upb_MessageDef *f',
      -- as a 'const' or 'volatile' after a name is passed over), where the name of a type may have
      -- scopes ('GLIBMM_API std::string f', 'EXPORT ns::T *f'). Not within the body of a function,
      -- which has names in other places, nor within the arguments of a macro which is used at the
      -- start of a declaration, or after another or a keyword which begins one ('EIGEN_STATIC_ASSERT
      -- (X, YOU MADE A MISTAKE)', Eigen's 'M (sqrt, ...) M (exp, the exponential)', 'typedef M (x)
      -- T;'), as only a constructor has parameters there, which are passed over too. The called_Names
      -- are the names of such macros ('G_DEFINE_AUTOPTR_CLEANUP_FUNC (T, f)', 'M (x) Type f ();'),
      -- and of one with its arguments after the ')' of parameters where the declaration ends after
      -- its own ('f (x) G_GNUC_PRINTF (1, 2);', which syslog-ng's evtlog.h has of GLib's, and which
      -- asked gcc of GLib's macros only where another odd name did),
      -- but within a class, where one may be a constructor, unless what follows its ')' can not
      -- follow a constructor's (maybe_Member), where a '*' or '&' follows the '(', as
      -- the name is then a type ('T (*f) (int);'), and after a type and a keyword, as it is then a
      -- function ('bool constexpr f (T x)'), and after another's ')', as ahead of a function's name
      -- ('EXPORT (int) f (void);'), where maybe_Called decides.
      --
      is
         Kind : constant Piece_Kind := (if Piece'Length > name_Room then Other     -- As no macro is so long.
                                                                     else Kind_of (Piece));
         ends_Access : Boolean          := False;                    -- Whether it is the ':' after such a name,
         is_First    : constant Boolean := piece_Line < the_Line;    -- and whether it is the first piece of its line.
      begin
         opens_Body := False;
         piece_Line := the_Line;

         if Index (Braces, body_Brace) /= 0     -- Within the body of a function.
         then
            return;
         end if;

         after_Lone := False;

         if lone_Line /= 0
         then
            if the_Line > lone_Line     -- As nothing else is on its line.
            then
               add_Odd (Text_of (lone_Name), Macros_of (lone_Part, lone_Part), To => Result.odd_Names);
               after_Lone := True;
            end if;

            lone_Line := 0;
         end if;

         if         Piece = ":"
           and then code_Latest = Name
           and then (prior_Access or else member_Named)     -- As 'public Q_SLOTS:' or 'Q_SIGNALS:'.
           and then Openers.is_Empty
           and then in_Arguments = 0
           and then length (Braces) > 0
           and then Element (Braces, length (Braces)) = class_Brace
         then
            add_Odd (Text_of (latest_Name), Macros_of (latest_Part, latest_Part), To => Result.odd_Names);
            ends_Access := True;
         end if;

         case the_Alias
         is
            when None =>
               null;

            when after_Using =>
               the_Alias := (if Kind = Name then after_Alias else None);

            when after_Alias =>
               if Kind = Name
               then
                  alias_Name := to_unbounded_String (Piece);
                  alias_Part := the_Part;
                  the_Alias  := after_Name;
               else
                  the_Alias  := None;
               end if;

            when after_Name | after_Arguments =>
               if Piece = "="
               then
                  add_Odd (to_String (alias_Name) & (if the_Alias = after_Arguments then "(...)" else ""),
                           Macros_of (alias_Part, alias_Part),
                           To => Result.attribute_Names);
                  the_Alias := None;

               elsif         Piece     = "("
                     and then the_Alias = after_Name
               then
                  alias_Depth := 1;
                  the_Alias   := within_Arguments;
               else
                  the_Alias   := None;
               end if;

            when within_Arguments =>
               if Piece = "("
               then
                  alias_Depth := alias_Depth + 1;

               elsif Piece = ")"
               then
                  alias_Depth := alias_Depth - 1;

                  if alias_Depth = 0
                  then
                     the_Alias := after_Arguments;
                  end if;
               end if;
         end case;

         if Piece = "using"
         then
            the_Alias := after_Using;
         end if;

         case the_Angle
         is
            when None =>
               null;

            when after_Angle =>
               if Kind = Name
               then
                  angle_Name := to_unbounded_String (Piece);
                  angle_Part := the_Part;
                  the_Angle  := after_Name;
               else
                  the_Angle  := None;
               end if;

            when after_Name =>
               if Piece = "("
               then
                  angle_Depth := 1;
                  the_Angle   := within_Arguments;
               else
                  the_Angle   := None;
               end if;

            when within_Arguments =>
               if Piece = "("
               then
                  angle_Depth := angle_Depth + 1;

               elsif Piece = ")"
               then
                  angle_Depth := angle_Depth - 1;

                  if angle_Depth = 0
                  then
                     the_Angle := after_Arguments;
                  end if;

               elsif Kind = Ender     -- As the '<' was no template's.
               then
                  the_Angle := None;
               end if;

            when after_Arguments =>
               if Piece = "*"
               then
                  add_Odd (to_String (angle_Name), Macros_of (angle_Part, angle_Part), To => Result.called_Names);
               end if;

               the_Angle := None;
         end case;

         if         Piece       = "<"
           and then code_Latest = Name
         then
            the_Angle := after_Angle;
         end if;

         if         Piece in "const" | "volatile"     -- Between two names, as upb's 'UPB_INLINE const upb_MessageDef *f', two names ahead of
           and then code_Latest = Name                -- a '*', as no type has two, and not after the ')' of parameters ('f (x) const').
         then
            return;
         end if;

         if         not Openers.is_Empty
           and then Kind /= Closing
         then
            declare
               the_Group : Opener renames Openers (Openers.last_Index);
            begin
               the_Group.Declares   :=         the_Group.Declares
                                       or else Kind in Star | Fundamental | Tag | Qualifier | Typename
                                       or else (Kind  = Name and then the_Group.after_Name)
                                       or else (Piece = "."  and then the_Group.after_Dot);
               the_Group.is_Empty   := False;
               the_Group.after_Name := Kind  = Name;
               the_Group.after_Dot  := Piece = ".";
            end;
         end if;

         if is_Called
         then
            if Piece not in "*" | "&" | "^"
            then
               add_Odd (Text_of (called_Name), Macros_of (called_Part, called_Part), To => Result.called_Names);
            end if;

            is_Called := False;
         end if;

         case maybe_Called
         is
            when None | Opened =>
               null;

            when Closed =>     -- As 'A M (x) struct S ...' or 'A M (x) using T = U;', not 'T f (x);' nor 'T f (x) const' nor 'T f (x) ATTR;'.
               if maybe_Templated     -- Not as 'template <class U> C (U u) noexcept;'.
               then
                  if Kind in Tag | Fundamental | Operator | Typename | Scope
                  then
                     take_Maybe;
                  else
                     maybe_Called := (if Kind = Name then after_Name else None);
                  end if;

               elsif maybe_Member     -- Not as 'T (*f) (int);'.
               then
                  if        Kind in Tag | Declarer | Fundamental | Specifier | Qualifier | Typename | Operator | Scope
                    or else Piece in "}" | ";" | "using" | "public" | "private" | "protected"
                  then
                     take_Maybe;
                  else
                     maybe_Called := (if Kind = Name then after_Name else None);
                  end if;

               elsif Kind in Tag | Declarer | Fundamental | Specifier or else Piece in "}" | "using" | "namespace"
               then
                  take_Maybe;
               else
                  maybe_Called := (if Kind = Name then after_Name else None);
               end if;

            when after_Name =>     -- As 'A M (x) B T f ();' or 'A M (x) T *f ();', not 'T f (x) ATTR;' nor 'T f (x) ATTR (1, 2);'.
               if        Kind in Name | Star | Tag | Fundamental | Declarer | Specifier | Scope
                 or else Piece = "<"                             -- As Qt's 'Q_DECLARE_PRIVATE (C) QScopedPointer<P> d_ptr;'.
                 or else (maybe_Member and then Piece = "(")     -- As 'M (x) N (y)', within a class.
               then
                  take_Maybe;
               else
                  maybe_Called := None;
               end if;
         end case;

         if called_Ended
         then
            if Piece in ";" | "{" | "," | "="
            then
               add_Odd (to_String (pending_Called), Macros_of (called_Pending, called_Pending), To => Result.called_Names);
            end if;

            pending_Called := null_unbounded_String;
            called_Ended   := False;
         end if;

         if Pending /= ""
         then
            if Piece in ";" | "{" | "," | "="
            then
               add_Odd (to_String (Pending), Macros_of (pending_Part, pending_Part), To => Result.odd_Names);

            elsif         Piece        = "("
              and then in_Arguments = 0
              and then pending_Direct
            then
               pending_Called := Pending;
               called_Pending := pending_Part;
               called_Depth   := Natural (Openers.Length) + 1;
            end if;

            Pending := null_unbounded_String;
         end if;

         if Suspect.Length > 0
         then
            if Kind in Name | Fundamental
            then
               suspect_Names := suspect_Names + (if code_Latest = Scope then 0 else 1);     -- Not again of a qualified name.

            elsif Kind not in Specifier | Qualifier | Star | Scope
            then
               if suspect_Names >= 2
               then
                  add_Odd (Text_of (Suspect), Macros_of (suspect_Part, suspect_Part), To => Result.odd_Names);
               end if;

               Suspect.Length := 0;
            end if;
         end if;

         if         in_Scoped     -- Of the qualified name of a type after a name, as glibmm-2.4's 'GLIBMM_API std::string f (...)',
           and then in_Arguments = 0                                                      -- of its glibmmconfig.h, which no other odd name
         then                                                                             -- asked gcc of.
            if         Kind in Name | Star
              and then code_Latest = Name
              and then code_Prior  = Scope
            then
               add_Odd (Text_of (scoped_Lead) & " " & Text_of (latest_Name) & (if Kind = Name then " " & Piece else ""),
                        Macros_of (scoped_Part, (if Kind = Name then the_Part else latest_Part)),
                        To => Result.odd_Groups);
               in_Scoped := False;

            elsif not (        (Kind = Name and then code_Latest = Scope)
                       or else (Piece = "::" and then code_Latest = Name))
            then
               in_Scoped := False;
            end if;
         end if;

         if         Piece        = "::"
           and then code_Latest  = Name
           and then code_Prior   = Name
           and then in_Arguments = 0
           and then not after_Parameters
         then
            in_Scoped   := True;
            scoped_Lead := prior_Name;
            scoped_Part := prior_Part;
         end if;

         if in_Arguments > 0
         then
            null;     -- As nothing within the arguments of a macro counts.

         elsif Kind = Name
         then
            if after_Parameters
            then
               Pending        := to_unbounded_String (Piece);
               pending_Part   := the_Part;
               pending_Direct := code_Latest in Closing | Qualifier and then closed_Declares;

            elsif code_Latest = Name and then code_Prior = Name
            then
               add_Odd (Text_of (prior_Name) & " " & Text_of (latest_Name) & " " & Piece, Macros_of (prior_Part, the_Part), To => Result.odd_Groups);

            elsif code_Latest = Name and then code_Prior in Fundamental | Star
            then
               add_Odd (Text_of (latest_Name) & " " & Piece, Macros_of (latest_Part, the_Part), To => Result.odd_Groups);
            end if;

         elsif         Kind        in     Fundamental | Tag | Declarer
           and then code_Latest =      Name
           and then code_Prior  not in Tag | Scope
         then
            add_Odd (Text_of (latest_Name), Macros_of (latest_Part, latest_Part), To => Result.odd_Names);

         elsif         Kind        = Specifier
           and then code_Latest = Name
         then
            Suspect       := latest_Name;
            suspect_Part  := latest_Part;
            suspect_Names := 0;

         elsif         Kind        = Star
           and then code_Latest = Name
           and then code_Prior  = Name
         then
            add_Odd (Text_of (prior_Name) & " " & Text_of (latest_Name), Macros_of (prior_Part, latest_Part), To => Result.odd_Groups);

         elsif         Piece        in "{" | ":"
           and then code_Latest  =  Name
           and then code_Prior   =  Name
           and then code_Earlier =  Tag
         then
            add_Odd (Text_of (prior_Name), Macros_of (prior_Part, prior_Part), To => Result.odd_Names);

         elsif         Piece       =  "("
           and then code_Latest =  Name
           and then code_Prior  =  Tag
         then
            add_Odd (Text_of (latest_Name), Macros_of (latest_Part, latest_Part), To => Result.odd_Names);
         end if;

         if Piece = "("
         then
            if         Openers.is_Empty     -- A macro where an enumerator begins, as MLIR's 'LLVM_MARK_AS_BITMASK_ENUM (Largest)', of LLVM's BitmaskEnum.h,
              and then in_Arguments = 0     -- which defines it as 'LLVM_BITMASK_LARGEST_ENUMERATOR = Largest', as no enumerator has parameters.
              and then code_Latest = Name
              and then prior_Separates
              and then length (Braces) > 0
              and then Element (Braces, length (Braces)) = enumeration_Brace
            then
               add_Odd (Text_of (latest_Name), Macros_of (latest_Part, latest_Part), To => Result.called_Names);
            end if;

            if         Openers.is_Empty
              and then in_Arguments = 0
              and then code_Latest = Name
              and then (        (code_Prior in Name | Closing and then Index (Braces, declaration_Brace) = 0)
                        or else template_Named
                        or else (         member_Named
                                 and then the_Class /= 0
                                 and then not is_Class_Name (latest_Name)))     -- Within a class, not its constructor.
            then
               maybe_Called    := Opened;
               maybe_Name      := latest_Name;
               maybe_Part      := latest_Part;
               maybe_Prior     := (if code_Prior = Name and then not template_Named then prior_Name else (Text => <>, Length => 0));
               before_Part     := prior_Part;
               maybe_Templated := template_Named;
               maybe_Member    := not template_Named and then member_Named;
            end if;

            Openers.append (Opener' (Kind      => (if    in_Operator and then code_Latest /= Operator   then Operator     -- Its parameters, but
                                                   elsif in_Operator                                  then Other        -- the '(' of '()'.
                                                   elsif code_Latest = Name and then code_Prior = Tag then Attribute
                                                   else                                                    code_Latest),
                                     was_After => after_Parameters,
                                     of_Macro  =>          code_Latest = Name
                                                  and then code_Prior in Ender | Closing | Declarer | Specifier
                                                  and then not after_Parameters
                                                  and then not is_Class_Name (latest_Name),     -- Not a constructor, as 'explicit C (int) {', whose body is a function's.
                                     others    => <>));

            in_Operator := in_Operator and then code_Latest = Operator;

            if Openers.last_Element.of_Macro
            then
               in_Arguments := in_Arguments + 1;

               if         in_Arguments = 1                                          -- Not within those of another,
                 and then code_Prior /= Closing                                     -- nor after another's, as 'EXPORT (int) f (void);' (maybe_Called),
                 and then (        code_Prior   =  Ender                            -- nor after a type and a keyword, as 'bool constexpr f (T x)'
                           or else code_Earlier in Ender | Declarer | Specifier)    -- or 'T inline (max) ()',
                 and then Index (Braces, declaration_Brace) = 0                     -- nor within a class.
               then
                  is_Called   := True;
                  called_Name := latest_Name;
                  called_Part := latest_Part;
               end if;
            end if;

            after_Parameters := False;

         elsif Kind = Closing
         then
            if Openers.is_Empty
            then
               after_Parameters := False;
            else
               declare
                  the_Opener : constant Opener := Openers.last_Element;
               begin
                  Openers.delete_last;

                  closed_Declares := the_Opener.Declares or else the_Opener.is_Empty;

                  if         pending_Called /= ""
                    and then Natural (Openers.Length) + 1 = called_Depth
                  then
                     called_Ended := not the_Opener.Declares;

                     if not called_Ended
                     then
                        pending_Called := null_unbounded_String;
                     end if;
                  end if;

                  if Openers.is_Empty and then maybe_Called = Opened
                  then
                     maybe_Called := Closed;
                  end if;

                  if the_Opener.of_Macro
                  then
                     in_Arguments := in_Arguments - 1;
                  end if;

                  after_Parameters := (if    the_Opener.Kind = Attribute then the_Opener.was_After     -- As 'f (void) __attribute__ ((pure)) G_GNUC_CONST;'.
                                       elsif the_Opener.of_Macro         then False                    -- As 'M (x) Type f ();'.
                                       else  Openers.is_Empty and then the_Opener.Kind in Name | Closing | Operator);
               end;
            end if;

         elsif Kind = Ender
         then
            opens_Body       := Piece = "{" and then after_Parameters;
            after_Parameters := False;
            pending_Called   := null_unbounded_String;     -- Where its ')' did not come.
            in_Arguments     := 0;
            in_Operator      := False;
            Openers.clear;     -- As where the parts of an '#if' open more than they close.

            if maybe_Called = Opened
            then
               maybe_Called := None;
            end if;

         elsif Kind = Operator
         then
            in_Operator      := True;
            after_Parameters := False;

         elsif Kind not in Name | Qualifier | Attribute | Star
         then
            after_Parameters := False;
         end if;

         template_Named := after_Template and then Kind = Name;
         after_Template := False;

         if template_Depth > 0
         then
            if Piece = "<"
            then
               template_Depth := template_Depth + 1;

            elsif Piece in ">" | ">>"
            then
               template_Depth := Natural'Max (0, template_Depth - Piece'Length);
               after_Template := template_Depth = 0;

            elsif Kind = Ender
            then
               template_Depth := 0;
            end if;

         elsif latest_Template and then Piece = "<"
         then
            template_Depth := 1;
         end if;

         member_Named     :=          Kind = Name
                             and then (        code_Latest = Ender
                                       or else after_Access
                                       or else after_Lone
                                       or else (maybe_Member and then maybe_Called = after_Name));
         after_Access     := Piece = ":" and then (latest_Access or else ends_Access);
         prior_Access     := latest_Access;
         latest_Access    := Piece in "public" | "private" | "protected";
         latest_Template  := Piece = "template";
         code_Earlier     := code_Prior;
         code_Prior       := code_Latest;
         code_Latest      := Kind;
         prior_Name       := latest_Name;
         prior_Part       := latest_Part;
         prior_Separates  := latest_Separates;
         latest_Separates := Piece in "," | "{";

         if Kind = Name
         then
            latest_Name.Length                          := Piece'Length;
            latest_Name.Text (1 .. latest_Name.Length) := Piece;
            latest_Part                                 := the_Part;

            if         member_Named
              and then is_First
              and then Openers.is_Empty
              and then in_Arguments   = 0
              and then template_Depth = 0
              and then length (Braces) > 0
              and then Element (Braces, length (Braces)) = class_Brace
              and then not is_Class_Name (latest_Name)
            then
               lone_Name := latest_Name;
               lone_Part := the_Part;
               lone_Line := the_Line;
            end if;
         end if;
      end note_Odd;


      procedure add_Macro (Name : in String)
      --
      -- A part for C alone is not sure either, as it is so taken where an '#elif' follows a part
      -- for C++, which may test anything: '#if __cplusplus >= 201402L ... #elif defined (_MSC_VER)'.
      -- A '#define' with no name, as '#define (x)', is passed over. Of one which is sure, the
      -- macros which hide it are kept, as those of '#if !defined (MBEDTLS_AES_C)' in mbedtls's
      -- ctr_drbg.h, which its configuration defines, but not where it is defined so ahead with
      -- none.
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
            declare
               its_Hiding : constant String := hidden_By (but_Of => Name);
            begin
               if its_Hiding = ""
               then
                  Result.sure_Hiding.exclude (Name);

               elsif not Result.sure_Macros.contains (Name)
               then
                  Result.sure_Hiding.include (Name, its_Hiding);
               end if;
            end;

            Result.sure_Macros    .include (Name);
            Result.outright_Macros.include (Name);
         end if;
      end add_Macro;


      procedure read_Code      (Line  : in     String);
      procedure read_Condition (Line  : in     String;
                                Names : in out unbounded_String);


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
            if Directive not in "" | "if" | "ifdef" | "ifndef" | "elif" | "else" | "endif" | "include" | "include_next" | "import"
            then
               decide;     -- As of a '#define' or an '#error'.
            end if;

            if Directive = "error"
            then
               Result.has_Errors := True;

               declare
                  Named : Name_Set;
               begin
                  for Each of the_Tests
                  loop
                     Result.erring_Names.union (if Each.in_Else then Each.Asserted else Each.Negated);
                     Named.union (Each.Named);
                  end loop;

                  Result.erring_Tests.include (the_Line, Named);
               end;
            end if;

            if         Directive in "if" | "ifdef" | "ifndef" | "elif"
              and then Index (Braces, ada.Strings.maps.to_Set ("15")) /= 0     -- Within the braces of a structure, a union or a class,
              and then Index (Braces, body_Brace)  = 0     -- not of the body of a function.
            then
               for Each of Names_of (Rest)
               loop
                  if         Each (Each'First) not in '0' .. '9'
                    and then Each /= "defined"
                  then
                     Result.layout_Tests.include (Each);
                  end if;
               end loop;

               Result.layout_Pairs.union (compared_Pairs (Rest));
            end if;

            if Directive in "if" | "elif"
            then
               for Called of called_Names_of (Rest)
               loop
                  declare
                     Position : Names_Maps.Cursor;
                     Inserted : Boolean;
                  begin
                     Result.call_Tests.insert (Called, null_unbounded_String, Position, Inserted);

                     for Each of condition_Names (Rest)
                     loop
                        if Index (" " & Result.call_Tests (Position), " " & Each & " ") = 0
                        then
                           append (Result.call_Tests (Position), Each & " ");
                        end if;
                     end loop;
                  end;
               end loop;
            end if;

            if Directive in "if" | "ifdef" | "ifndef"
            then
               the_Tests.append (Tests'(others => <>));
            end if;

            if    the_Tests.is_Empty
            then
               null;

            elsif Directive = "endif"
            then
               the_Tests.delete_Last;

            else
               declare
                  Last : Tests renames the_Tests (the_Tests.last_Index);
               begin
                  if    Directive in "if" | "elif"
                  then
                     add_Tests (Rest, Last.Negated, Last.Asserted);
                     Last.Named.union (condition_Names (Rest));

                  elsif Directive = "ifdef"  and then first_Word (Rest) /= ""
                  then
                     Last.Asserted.include (first_Word (Rest));
                     Last.Named   .include (first_Word (Rest));

                  elsif Directive = "ifndef" and then first_Word (Rest) /= ""
                  then
                     Last.Negated.include (first_Word (Rest));
                     Last.Named  .include (first_Word (Rest));

                  elsif Directive = "else"
                  then
                     Last.in_Else := True;
                  end if;
               end;
            end if;

            if    Directive = "undef"
            then
               has_Undefines := True;

            elsif Directive in "define" | "include" | "include_next" | "import"
            then
               has_More := True;
            end if;

            if Directive in "if" | "ifdef" | "ifndef"
            then
               part_Names.append (null_unbounded_String);
               Decided   .append (False);

               if_Braces   .append (Braces);
               first_Braces.append (null_unbounded_String);
               if_Spaces   .append (Spaces);
               first_Spaces.append (null_unbounded_String);
               has_Ended   .append (False);
               read_Condition (Rest, part_Names (part_Names.last_Index));

               declare
                  is_Negative : constant Boolean :=         Directive = "ifndef"     -- As of the guard which nearly every header has.
                                                    or else (Rest /= "" and then Rest (Rest'First) = '!');

                  -- A part which swig4ada sees where no macro is defined but its own is taken
                  -- for one which it sees, and its '#else' for one which it may not, as of
                  -- '#ifndef': else an '#if (!defined (A) && ...) || defined (B)' was doubtful,
                  -- and its '#else' sure, as boost's type_index.hpp has ahead of its include of
                  -- ctti_type_index.hpp, which g++ does not read. So is one which begins with a
                  -- '!' and may test a macro of the library, which another header may define,
                  -- as is_Bare takes it for undefined: boost's config/typeof.hpp has '#if
                  -- !defined (BOOST_MPL_CFG_HAS_TYPEOF) && ... && (defined (BOOST_MPL_CFG_GCC) &&
                  -- BOOST_MPL_CFG_GCC >= 0x0302 || ...)', which config/gcc.hpp defines where
                  -- __GNUC__ is, and the draft placed vector/aux_/begin_end.hpp, a specialization
                  -- of 'begin_impl', ahead of the begin_end_fwd.hpp which declares it, as
                  -- swig4ada told (Warning 317). But not one which tests only the compiler's and
                  -- the platform's macros, and does not hold where none is defined, as php's TSRM.h
                  -- includes its zend_config.w32.h, which defines ZEND_API as
                  -- '__declspec(dllimport)', within '#if !defined(__CYGWIN__) && defined(_WIN32)',
                  -- which swig4ada does not see, so that a draft placed it, and swig4ada stopped
                  -- at ZEND_API.
                  --
                  is_Seen : constant Boolean :=         Directive = "ifndef"
                                                or else (         Directive = "if"
                                                         and then (        (Rest /= "" and then Rest (Rest'First) = '!' and then may_be_Own (Rest))
                                                                   or else is_Bare (Rest)));
               begin
                  if Index (Rest, "__cplusplus") /= 0
                  then
                     the_Conditions.append (if is_Negative then for_C else for_CPP);
                  else
                     the_Conditions.append (if is_Seen then Likely else Doubtful);
                  end if;

                  was_Likely.append (the_Conditions.last_Element = Likely);
                  has_Elifs .append (False);

                  the_Macros.append (to_unbounded_String (tested_Macro (Directive, Rest)));     -- Of use but where the part is doubtful.
                  is_Hidden .append (hides_Part);
                  the_Tested.append (to_unbounded_String (if    Directive = "ifdef"  then  "defined (" & Rest & ")"
                                                          elsif Directive = "ifndef" then "!defined (" & Rest & ")"
                                                          else  "(" & Rest & ")"));
                  the_Priors.append (null_unbounded_String);
                  Defined_in .append (null_unbounded_String);
                  CPP_Defined.append (null_unbounded_String);
                  every_Part .append (common_Maps.Empty_Map);
               end;

               begin_Part;

            elsif         Directive in "else" | "elif"
                 and then not the_Conditions.is_Empty
            then
               note_Common;     -- Of the part which ends.
               CPP_Defined (CPP_Defined.last_Index) := null_unbounded_String;
               read_Condition (Rest, part_Names (part_Names.last_Index));

               if Directive = "elif"     -- Whose names have not been taken.
               then
                  Decided   (Decided  .last_Index) := False;
                  has_Elifs (has_Elifs.last_Index) := True;
               end if;

               -- Not a part after one which is taken for seen, as boost fusion's vector_chooser.hpp
               -- has '#if FUSION_MAX_VECTOR_SIZE <= 10', then '#elif FUSION_MAX_VECTOR_SIZE <= 20'
               -- and so on, each of which is bare, so that every other part was taken for seen,
               -- and the draft followed the includes of vector_chooser10.hpp, 30 and 50, which
               -- stopped swig4ada, as each specializes a template of another number of parameters.
               --
               the_Conditions (the_Conditions.last_Index) := (case the_Conditions.last_Element
                                                              is
                                                                 when Likely   => Doubtful,
                                                                 when Doubtful => (if         (Directive = "else" or else is_Bare (Rest))     -- As one of an '#if' is.
                                                                                     and then not was_Likely.last_Element then Likely else Doubtful),
                                                                 when for_CPP  => for_C,
                                                                 when for_C    => for_CPP);

               if the_Conditions.last_Element = Likely
               then
                  was_Likely (was_Likely.last_Index) := True;
               end if;
               if Directive = "elif"     -- Which tests something else.
               then
                  the_Macros (the_Macros.last_Index) := null_unbounded_String;
               end if;

               is_Hidden (is_Hidden.last_Index) := hides_Part;

               if the_Tested.last_Element /= ""     -- Not after an '#else'.
               then
                  the_Priors (the_Priors.last_Index) := the_Priors.last_Element
                                                        & (if the_Priors.last_Element = "" then "" else " && ")
                                                        & "!(" & the_Tested.last_Element & ")";
               end if;

               the_Tested (the_Tested.last_Index) := (if Directive = "elif" then to_unbounded_String ("(" & Rest & ")")
                                                                            else null_unbounded_String);

               forget_Part;

               if not has_Ended.last_Element
               then
                  first_Braces (first_Braces.last_Index) := Braces;
                  first_Spaces (first_Spaces.last_Index) := Spaces;
                  has_Ended    (has_Ended   .last_Index) := True;
               end if;

               Braces := if_Braces.last_Element;
               Spaces := if_Spaces.last_Element;
               begin_Part;

            elsif         Directive = "endif"
                 and then not the_Conditions.is_Empty
            then
               note_Common;

               declare
                  is_Whole : constant Boolean         := the_Tested.last_Element = "";     -- Its last part is an '#else'.
                  is_Pair  : constant Boolean         :=          the_Conditions.last_Element in for_CPP | for_C     -- Of a part for C++ alone and one for C.
                                                         and then not has_Elifs.last_Element;
                  Common   : constant common_Maps.Map := every_Part.last_Element;

                  Kept    : constant String  := (if         the_Conditions.last_Element = Likely
                                                   and then Index (the_Macros.last_Element, " ") = 0
                                                 then to_String (the_Macros.last_Element)
                                                 else "");
                  Names   : unbounded_String := Defined_in (Defined_in.last_Index) & " ";
                  Place   : Natural          := (if Kept = "" then 0 else Index (Names, " " & Kept & " "));
                  is_Kept : constant Boolean := Place /= 0;     -- The part defines it, as above, so it is not forgotten.
               begin
                  while Place /= 0     -- Each time, as it may be defined again.
                  loop
                     delete (Names, Place, Place + Kept'Length);
                     Place := Index (Names, " " & Kept & " ");
                  end loop;

                  Defined_in (Defined_in.last_Index) := unbounded_Slice (Names, 1, Length (Names) - 1);

                  the_Conditions.delete_last;
                  the_Macros    .delete_last;
                  the_Tested    .delete_last;
                  the_Priors    .delete_last;

                  forget_Part;
                  Defined_in .delete_last;
                  CPP_Defined.delete_last;

                  if is_Kept
                  then
                     append (Defined_in (Defined_in.last_Index), " " & Kept);
                  end if;

                  if is_Whole
                  then
                     for Each in Common.iterate
                     loop
                        declare
                           Name       : constant String            := common_Maps.Key     (Each);
                           Definition : constant common_Definition := common_Maps.Element (Each);
                        begin
                           if         Definition.is_Seen
                             and then not Defined.contains (Name)     -- As the macro of an '#ifndef' is kept.
                           then
                              Defined.insert (Name, (Text  => Definition.Text,
                                                     Since => Result.Includes.last_Index + 1));
                              append (Defined_in (Defined_in.last_Index), " " & Name);

                              if is_Pair     -- As each of its #defines is within a part for C or for C++ alone.
                              then
                                 add_Macro (Name);
                              end if;
                           end if;
                        end;
                     end loop;
                  end if;

                  every_Part.delete_last;
               end;

               part_Names.delete_last;
               Decided   .delete_last;

               if has_Ended.last_Element
               then
                  Braces := first_Braces.last_Element;
                  Spaces := first_Spaces.last_Element;
               end if;

               if_Braces   .delete_last;
               first_Braces.delete_last;
               if_Spaces   .delete_last;
               first_Spaces.delete_last;
               has_Ended   .delete_last;
               was_Likely  .delete_last;
               has_Elifs   .delete_last;
               is_Hidden   .delete_last;
               begin_Part;

            elsif         is_Within (for_CPP)
                 and then Directive /= "include"     -- Which is doubtful (value_Condition).
            then
               if Directive = "define"
               then
                  declare
                     Last : Natural := Rest'First - 1;
                  begin
                     while Last < Rest'Last and then is_Word (Rest (Last + 1))
                     loop
                        Last := Last + 1;
                     end loop;

                     if Last >= Rest'First
                     then
                        -- It is defined in some part, as the Macros are, though only its name is
                        -- read: else a macro which Qt's qglobal.h defines within '#if defined
                        -- (__cplusplus)', as Q_ALWAYS_INLINE, was taken for one which no header
                        -- of the draft defines, and the draft defined it ahead of them, at which
                        -- swig4ada warned of the redefinition (its Warning 207).
                        --
                        Result.Macros.include (Rest (Rest'First .. Last));

                        if the_Conditions.last_Element = for_CPP     -- Within it, not a part within it.
                        then
                           append (CPP_Defined (CPP_Defined.last_Index), " " & Rest (Rest'First .. Last));
                        end if;
                     end if;
                  end;
               end if;

            elsif Directive = "define"
            then
               for Each in Rest'Range
               loop
                  if        not is_Word (Rest (Each))
                    or else Each = Rest'Last
                  then
                     declare
                        Name : constant String := Rest (Rest'First .. (if is_Word (Rest (Each)) then Each else Each - 1));
                     begin
                        add_Macro (Name);

                        if         Name /= ""
                          and then Rest (Each) = '('
                        then
                           Result.function_Macros.include (Name);

                           if        has_Code_Word (Rest (body_First (Rest) .. Rest'Last), Name)                    -- As its own name is not expanded again within it,
                             or else Trim (Rest (body_First (Rest) .. Rest'Last), ada.Strings.Both) = ""              -- or where it is nothing, as tcl.h's
                           then                                                                                      -- 'Tcl_DumpActiveMemory(x)', as a call of
                              Result.calling_Macros.include (Name);                                                  -- it is then none.
                           end if;

                           declare
                              Head : constant String := called_Head (Rest);
                           begin
                              if Head /= ""
                              then
                                 declare
                                    Position : Names_Maps.Cursor;
                                    Inserted : Boolean;
                                 begin
                                    Result.called_Heads.insert (Name, null_unbounded_String, Position, Inserted);

                                    if not has_Code_Word (to_String (Result.called_Heads (Position)), Head)
                                    then
                                       append (Result.called_Heads.Reference (Position).Element.all, " " & Head);
                                    end if;
                                 end;
                              end if;
                           end;
                        end if;

                        if Name /= ""
                        then
                           forget (Name);     -- Any definition before.
                           Defined.insert (Name, (Text  => to_unbounded_String (Rest),
                                                  Since => Result.Includes.last_Index + 1));
                           append (Defined_in (Defined_in.last_Index), " " & Name);

                           if         Name'Length < Rest'Length     -- With parameters or a body.
                             and then not is_Within (Doubtful)
                           then
                              seen_Bodies.include (Name);
                           end if;

                           if         not is_Within (Doubtful)     -- Its latest outside any doubtful part, as of the sure_Macros:
                             and then not is_Within (for_C)            -- boost's config/limits.hpp defines BOOST_PP_LIMIT_VARIADIC
                           then                                        -- again within '# if defined (BOOST_PP_LIMIT_TUPLE)'.
                              if Rest (Each) = '('
                              then
                                 Result.sure_Values.exclude (Name);
                              else
                                 Result.sure_Values.include (Name, Rest);
                              end if;

                              if not (         not the_Conditions.is_Empty                       -- As its guard, or a default which it
                                      and then the_Conditions.last_Element = Likely              -- gives within '#ifndef NAME', not one
                                      and then to_String (the_Macros.last_Element) = Name)     -- which an include undefines, which a
                              then                                                             -- compiler keeps after the includes.
                                 Result.handed_Macros.include (Name, Result.Includes.last_Index + 1);
                              else
                                 Result.handed_Macros.exclude (Name);
                              end if;
                           end if;
                        end if;
                     end;

                     exit;
                  end if;
               end loop;

               if         Rest /= ""
                 and then (for all Each of Rest => is_Word (Each))
               then
                  if Kind_of (Rest) = Name     -- Not a keyword, as tcl.h's 'const', for compilers without it, within '#ifdef NO_CONST',
                  then                         -- by which a draft read every 'const' of Tcl's headers as nothing.
                     Result.empty_Macros.include (Rest);
                  end if;
               else
                  declare
                     code_Prior  : constant unbounded_String := Prior;      -- The code's, as the last pieces of a body are not those ahead of the
                     code_Latest : constant unbounded_String := Latest;     -- code after it: tkInt.h's '# define c_class class', for C alone, is not
                  begin                                                       -- 'class MODULE_SCOPE' with the line which follows its '#else'.
                     in_Definition := True;
                     read_Code (Rest (body_First (Rest) .. Rest'Last));     -- Its name and parameters are no use of them, as pyconfig.h's
                     in_Definition := False;                                -- '#define HAVE_WCHAR_H 1' is not of HAVE_WCHAR_H.
                     Prior         := code_Prior;
                     Latest        := code_Latest;
                  end;

                  if body_First (Rest) <= Rest'Last
                  then
                     the_Bodies.append (Rest);
                  end if;
               end if;

            elsif Directive = "undef"
            then
               if         not is_Within (Doubtful)                     -- Where swig4ada sees it,
                 and then not is_Within (for_C)
                 and then not Result.outright_Macros.contains (Rest)     -- ahead of any definition of the header's own there,
                 and then not Result.tested_Names   .contains (Rest)     -- but one which it tests, as an X-macro which its includer
                 and then not Result.borrowed_Names .contains (Rest)     -- is to define, as LLVM's OMPKinds.def does OMP_REQUIRES_TRAIT,
                 and then is_Reached (Rest)                               -- which Draft would pass over (add_Declaring).
               then
                  Result.borrowed_Names.include (Rest);
               end if;

               forget (Rest);
               Result.undone_Macros.include (Rest);

               if         not is_Within (Doubtful)
                 and then not is_Within (for_C)
               then
                  Result.sure_Macros  .exclude (Rest);
                  Result.sure_Hiding  .exclude (Rest);
                  Result.sure_Values  .exclude (Rest);
                  Result.handed_Macros.exclude (Rest);
               end if;

            elsif         Directive = "include"
                 and then (        (Rest'Length > 2 and then Rest (Rest'First) in '"' | '<')
                           or else (         Rest /= ""                                       -- A computed include, of a macro, whose
                                    and then Rest (Rest'First) not in '0' .. '9'              -- Name Draft finds as it visits the header.
                                    and then (for all Each of Rest => is_Word (Each))))
            then
               declare
                  is_Computed : constant Boolean := Rest (Rest'First) not in '"' | '<';
                  is_Quoted   : constant Boolean := Rest (Rest'First) = '"';
                  Last        : constant Natural := (if is_Computed then Rest'Last + 1
                                                     else Index (Rest, (if is_Quoted then """" else ">"), From => Rest'First + 1));
               begin
                  if Last /= 0
                  then
                     declare
                        Name   : constant String  := (if is_Computed then "" else Rest (Rest'First + 1 .. Last - 1));
                        Needed : constant Name_Set := Names_of (needed_Macro);
                        Sure   : constant Boolean  := (for some Each of Needed => Result.sure_Macros.contains (Each));
                        Hiding : unbounded_String  := to_unbounded_String (hidden_By);
                     begin
                        if         is_Within (Doubtful)
                          and then Sure
                          and then (for all Each of Needed => not Result.sure_Macros.contains (Each)     -- It is likely by a macro which the
                                                              or else Result.sure_Hiding.contains (Each))     -- header defines, which may be hidden.
                        then
                           for Each of Needed
                           loop
                              if Result.sure_Hiding.contains (Each)
                              then
                                 append (Hiding, Result.sure_Hiding (Each));
                              end if;
                           end loop;
                        end if;

                        if not (for some Each of is_Hidden => Each)     -- Which neither swig4ada nor a compiler reads.
                        then
                           Result.Includes.append (Include' (Name            => to_unbounded_String (Name),
                                                             is_Quoted       => is_Quoted,
                                                             is_Doubtful     => (is_Within (Doubtful) and then not Sure) or else is_Within (for_CPP),
                                                             is_Late         => False,     -- Set when the declarations have been counted.
                                                             in_Declaration  => Index (Braces, ada.Strings.maps.to_Set ("1235")) /= 0,
                                                             Scope           => to_unbounded_String (Scope_of (to_String (Spaces))),
                                                             needed_Macro    => to_unbounded_String (needed_Macro),
                                                             value_Condition => to_unbounded_String (value_Condition),
                                                             prior_Condition => to_unbounded_String (prior_Condition),
                                                             hiding_Macros   => (if Hiding = "" then Hiding else Hiding & " "),
                                                             Macro           => to_unbounded_String (if is_Computed then Rest else ""),
                                                             Line            => the_Line));
                           prior_Counts.append (declaration_Count);

                           if         not is_Quoted
                             and then not is_Computed
                             and then Index (Name, ".") = 0     -- As <string>, which only C++ has.
                             and then not is_Within (for_CPP)
                           then
                              Result.is_CPP := True;
                           end if;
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
         if not in_Definition
         then
            note_Odd (Piece);
         end if;

         if not in_Definition
         then
            if         Piece in "struct" | "union" | "class"
              and then template_Angles = 0
              and then Depth = 0            -- Not within the arguments of a macro, as 'SPA_DEFINE (pw, struct pw, { ... })'.
              and then Latest /= "enum"     -- As 'enum class E {'.
            then
               class_Head := True;
               head_Done  := False;
               head_Name.Length := 0;

            elsif class_Head
            then
               if Piece in ":" | "<"
               then
                  head_Done := True;

               elsif     is_Identifier
                 and then not head_Done
                 and then Depth = 0     -- As 'class alignas (16) C'.
                 and then Piece'Length <= name_Room
                 and then Kind_of (Piece) = Name
               then
                  head_Name.Text (1 .. Piece'Length) := Piece;
                  head_Name.Length                   := Piece'Length;
               end if;
            end if;

            if template_Angles > 0
            then
               if Piece = "<"
               then
                  template_Angles := template_Angles + 1;

               elsif Piece in ">" | ">>"
               then
                  template_Angles := Natural'Max (0, template_Angles - Piece'Length);

               elsif Piece in ";" | "{" | "}"
               then
                  template_Angles := 0;
               end if;

            elsif template_Word and then Piece = "<"
            then
               template_Angles := 1;
            end if;

            template_Word := Piece = "template";
         end if;

         if         in_Namespace     -- Its name, or a part of it.
           and then not in_Definition
           and then Piece not in "{" | ";"
         then
            if (if is_Identifier then space_Name = "" or else ada.Strings.unbounded.Tail (space_Name, 2) = "::"
                else                  Piece = "::" and then space_Name /= "" and then ada.Strings.unbounded.Tail (space_Name, 2) /= "::")
            then
               append (space_Name, Piece);
            else
               odd_Space := True;     -- As of 'namespace std _GLIBCXX_VISIBILITY (default) {' or 'namespace [[deprecated]] old {'.
            end if;
         end if;

         if is_Identifier
         then
            declare
               Position : Name_Sets.Cursor;
               Inserted : Boolean;
            begin
               Result.Names.insert (Piece, Position, Inserted);

               if in_Definition
               then
                  if Inserted
                  then
                     Result.body_Names.insert (Piece);
                  else
                     Result.inner_Names.exclude (Piece);
                  end if;

               else
                  if         not Inserted                        -- As a name new to the Names is of the code.
                    and then not Result.body_Names.is_Empty     -- As most headers have few such names, which are looked up but in them.
                  then
                     Result.body_Names.exclude (Piece);
                  end if;

                  if Index (Braces, body_Brace) /= 0
                  then
                     if Inserted
                     then
                        Result.inner_Names.insert (Piece);
                     end if;

                  elsif not Inserted
                  then
                     Result.inner_Names.exclude (Piece);
                  end if;
               end if;
            end;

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

            if         Piece = "namespace"
              and then not in_Definition
            then
               in_Namespace := True;
               space_Name   := null_unbounded_String;
               odd_Space    := False;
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
               class_Head   := False;
            end if;

         elsif Piece = ";"
         then
            declaration_Count := declaration_Count + 1;
            in_Structure      := False;
            class_Head        := False;
            in_Typedef        := False;
            in_Namespace      := False;     -- As 'namespace fs = std::filesystem;'.

         elsif Piece = "}"
         then
            if         not in_Definition
              and then Braces /= ""
            then
               if Element (Braces, length (Braces)) = namespace_Brace     -- Its name goes too.
               then
                  delete (Spaces, (if length (Spaces) <= 1 then 1
                                   else Index (Spaces, ";", From => length (Spaces) - 1, Going => ada.Strings.Backward) + 1),
                          length (Spaces));
               end if;

               delete (Braces, length (Braces), length (Braces));

               if not class_Names.is_Empty     -- As in most of the braces of C.
               then
                  class_Names.set_Length (ada.Containers.Count_Type'Min (class_Names.Length,
                                                                         ada.Containers.Count_Type (ada.Strings.unbounded.Count (Braces, [1 => class_Brace]))));
               end if;
            end if;

         elsif Piece = "{"
         then
            -- An enumeration with no name is no type which a declaration may use, and its
            -- literals are but constants, as those of macros are. One in the body of a macro
            -- counts, as where the macro is used it defines one, as subversion's 'svn_errno_t'.
            --
            Result.has_Structures   := Result.has_Structures   or else (in_Structure and then not is_Enumeration);
            Result.has_Enumerations := Result.has_Enumerations or else (in_Structure and then     is_Enumeration
                                                                                     and then     is_Named);

            if not in_Definition
            then
               if in_Namespace
               then
                  append (Spaces, (if odd_Space then null_unbounded_String else space_Name) & ';');     -- As one with no name, which no scope is given in.
               end if;

               append (Braces, (if    in_Namespace                           then namespace_Brace
                                elsif Latest = "extern"                      then '0'     -- The "C" of 'extern "C"' is no piece.
                                elsif opens_Body                             then '2'
                                elsif in_Structure and then is_Enumeration   then enumeration_Brace
                                elsif class_Head                             then class_Brace
                                else                                              '1'));

               if Element (Braces, length (Braces)) = class_Brace
               then
                  class_Names.set_Length (ada.Containers.Count_Type (ada.Strings.unbounded.Count (Braces, [1 => class_Brace]) - 1));
                  class_Names.append (head_Name);
               end if;
            end if;

            in_Namespace := False;
            class_Head   := False;
         end if;

         if Prior = "std" and then Latest = "::" and then is_Identifier
         then
            Result.standard_Names.include (Piece);
         end if;

         -- A '::' counts by what follows it, a name, a '~' or a '*' ('std::string', '::~C', 'C::*p'),
         -- as C has it between the operands of an 'asm', whose literals are passed over ('__asm__
         -- volatile ("" ::"r" (m))', '::: "memory"'): upb's port/def.inc has one in the body of a
         -- macro, and its port/sanitizers.h in an inline function.
         --
         if        (Latest = "::"        and then (is_Identifier or else Piece in "~" | "*"))
           or else (Latest = "class"     and then is_Identifier)
           or else (Latest = "namespace" and then (is_Identifier or else Piece = "{"))
           or else (Latest = "template"  and then Piece = "<")
           or else (        Latest = "*"                           -- A reference to a pointer, as hdr10plus.h's 'uint8_t *&cim', which C has but
                    and then Piece  = "&"                           -- as a product of an address, which no declaration has, so not in the body
                    and then not in_Definition                      -- of a function, nor of a macro.
                    and then Index (Braces, body_Brace) = 0)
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


      procedure read_Condition (Line  : in     String;
                                Names : in out unbounded_String)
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
                  append (Names, " " & Line (First .. Each));
               end if;
            else
               First := Each + 1;
            end if;
         end loop;
      end read_Condition;


      procedure expand_Bodies
      --
      -- A name which is only in the body of a macro which the header defines, and which its code
      -- expands, is expanded where the header is read, so it is no longer one of the body_Names:
      -- clang's DeclNodes.inc defines 'TRANSLATIONUNIT(Type, Base)' as 'DECL(Type, Base)', and
      -- its code has 'TRANSLATIONUNIT(TranslationUnit, Decl)', with the DECL which ASTFwd.h
      -- defines ahead of including it. So too by the body of a macro which such a body names.
      -- The parameters of a macro are no names of its expansion. Such names are kept as the
      -- expanded_Names, and of the rest, the macros whose bodies name each, as the body_Users.
      --
      is
         function Name_of (Definition : in String) return String
         is
            Last : Natural := Definition'First - 1;
         begin
            while         Last < Definition'Last
                 and then is_Word (Definition (Last + 1))
            loop
               Last := Last + 1;
            end loop;

            return Definition (Definition'First .. Last);
         end Name_of;


         Expanded : Name_Set;     -- The macros which the code names, and those which their bodies name,
         Reached  : Name_Set;     -- and the body_Names which those bodies name.
         Scanned  : array (1 .. the_Bodies.last_Index) of Boolean := [others => False];
         Changed  : Boolean := True;


         procedure scan (Definition : in String)
         is
            Name       : constant String   := Name_of    (Definition);
            First      : constant Positive := body_First (Definition);
            Parameters :          String renames Definition (Definition'First + Name'Length .. First - 1);     -- As '(Type, Base)'.
            Cursor     :          Positive := First;
            Last       :          Natural;
         begin
            while Cursor <= Definition'Last
            loop
               if Definition (Cursor) in '"' | '''
               then
                  Cursor := literal_End (Definition, Cursor) + 1;

               elsif is_Word (Definition (Cursor))
               then
                  Last := Cursor;

                  while         Last < Definition'Last
                       and then is_Word (Definition (Last + 1))
                  loop
                     Last := Last + 1;
                  end loop;

                  declare
                     Word : String renames Definition (Cursor .. Last);
                  begin
                     if         Result.body_Names.contains (Word)
                       and then not has_Code_Word (Parameters, Word)
                     then
                        Reached.include (Word);

                        if not Expanded.contains (Word)     -- As it may be a macro of the header too.
                        then
                           Expanded.insert (Word);
                           Changed := True;
                        end if;
                     end if;
                  end;

                  Cursor := Last + 1;

               else
                  Cursor := Cursor + 1;
               end if;
            end loop;
         end scan;


         procedure note_Users (Definition : in String)
         --
         -- Into the body_Users, the macro of the Definition, for each of the body_Names which its
         -- body names, but its parameters.
         --
         is
            Name       : constant String   := Name_of    (Definition);
            First      : constant Positive := body_First (Definition);
            Parameters :          String renames Definition (Definition'First + Name'Length .. First - 1);
            Cursor     :          Positive := First;
            Last       :          Natural;
         begin
            while Cursor <= Definition'Last
            loop
               if Definition (Cursor) in '"' | '''
               then
                  Cursor := literal_End (Definition, Cursor) + 1;

               elsif is_Word (Definition (Cursor))
               then
                  Last := Cursor;

                  while         Last < Definition'Last
                       and then is_Word (Definition (Last + 1))
                  loop
                     Last := Last + 1;
                  end loop;

                  declare
                     Word : String renames Definition (Cursor .. Last);
                  begin
                     if         Result.body_Names.contains (Word)
                       and then not has_Code_Word (Parameters, Word)
                     then
                        declare
                           Position : Names_Maps.Cursor;
                           Inserted : Boolean;
                        begin
                           Result.body_Users.insert (Word, null_unbounded_String, Position, Inserted);

                           declare
                              Users : unbounded_String renames Result.body_Users.Reference (Position).Element.all;
                           begin
                              if        length (Users) < Name'Length + 1     -- As a body may name it again, after which the
                                or else Slice (Users, length (Users) - Name'Length,  length (Users))     -- latest user is this.
                                        /= " " & Name
                              then
                                 append (Users, " " & Name);
                              end if;
                           end;
                        end;
                     end if;
                  end;

                  Cursor := Last + 1;

               else
                  Cursor := Cursor + 1;
               end if;
            end loop;
         end note_Users;

      begin
         for Each of the_Bodies
         loop
            declare
               Name : constant String := Name_of (Each);
            begin
               if         Result.Names.contains (Name)
                 and then not Result.body_Names.contains (Name)
               then
                  Expanded.include (Name);
               end if;
            end;
         end loop;

         while Changed
         loop
            Changed := False;

            for Each in Scanned'Range
            loop
               if         not Scanned (Each)
                 and then Expanded.contains (Name_of (the_Bodies (Each)))
               then
                  Scanned (Each) := True;
                  scan (the_Bodies (Each));
               end if;
            end loop;
         end loop;

         Result.body_Names.difference (Reached);
         Result.expanded_Names := Reached;

         if not Result.body_Names.is_Empty
         then
            for Each of the_Bodies
            loop
               note_Users (Each);
            end loop;
         end if;
      end expand_Bodies;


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

               else
                  decide;
                  has_More := True;

                  if not is_Within (for_CPP)
                  then
                     read_Code (Line);
                  end if;
               end if;
            end if;
         end;

         First    := Last     + 1;
         the_Line := the_Line + 1;
      end loop;

      if maybe_Called in Closed | after_Name     -- As where it ends the header, which no declaration does.
      then
         take_Maybe;
      end if;

      if not Result.body_Names.is_Empty
      then
         expand_Bodies;
      end if;

      for Each in 1 .. Result.Includes.last_Index
      loop
         Result.Includes (Each).is_Late := prior_Counts (Each) > declaration_Count / 2;
      end loop;

      Result.is_Bare    := declaration_Count = 0;
      Result.is_Undoing := has_Undefines and not has_More;
      Result.erring_Names.difference (Result.Macros);     -- As its guard, which would hide it.
      Result.empty_Macros.difference (seen_Bodies);       -- As a draft's definition of one as nothing would clash with that which swig4ada sees.

      declare
         Handed : Place_Maps.Map renames Result.handed_Macros;
         Cursor : Place_Maps.Cursor := Handed.first;
         Next   : Place_Maps.Cursor;
      begin
         while Place_Maps.has_Element (Cursor)
         loop
            Next := Place_Maps.next (Cursor);

            if        Place_Maps.Element (Cursor) > Result.Includes.last_Index     -- As none follows its latest definition,
              or else not Result.sure_Macros.contains (Place_Maps.Key (Cursor))     -- or it is not sure, as where it is defined again in a part.
            then
               Handed.delete (Cursor);
            end if;

            Cursor := Next;
         end loop;
      end;

      while not Defined.is_Empty
      loop
         forget (Defined.first_Key);
      end loop;

      return Result;
   end to_Header;



   function needed_Names (the_Include : in Include) return Name_Set
   is
   begin
      return Names_of (to_String (the_Include.needed_Macro));
   end needed_Names;


   function Ahead_of (Values    : in Definition_Map;
                      Condition : in String;
                      Asking    : in Known_Macros;
                      Includer  : in String) return Known_Macros
   --
   -- The Values defined so, and any other which may be; and where the Condition asks by an
   -- operator, as '__has_include', what answers it, of the Asking, at the Home of the Includer
   -- (is_Likely), which an include which asks of none need not copy.
   --
   is
      Result : Known_Macros;
   begin
      Result.Predefined := Values;

      for Each in Values.iterate
      loop
         Result.Names.include (Definition_Maps.Key (Each));
      end loop;

      if         Asking.Queries /= null
        and then Index (Condition, "__has_") /= 0
      then
         Result.Queries     := Asking.Queries;
         Result.Library     := Asking.Library;
         Result.Folders     := Asking.Folders;
         Result.CPP_Version := Asking.CPP_Version;
         Result.C_Version   := Asking.C_Version;
         Result             := at_Home (Result, Includer);

         if         Asking.Predefined.contains ("__GNUC__")     -- As gcc's own operators are defined where it is, as by '-compiler-macros'.
           and then not Values.contains ("__GNUC__")
         then
            Result.Predefined.include ("__GNUC__", Asking.Predefined ("__GNUC__"));
            Result.Names     .include ("__GNUC__");
         end if;
      end if;

      return Result;
   end Ahead_of;



   function is_Likely (the_Include : in Include;   Values   : in Definition_Map;
                                                   is_CPP   : in Boolean;
                                                   Asking   : in Known_Macros;
                                                   Includer : in String) return Boolean
   is
      Condition : constant String := to_String (the_Include.value_Condition);
   begin
      return         Condition /= ""
             and then doubtful_Parts ("#if " & Condition & LF & "x" & LF & "#endif" & LF, is_CPP,
                                      Ahead_of (Values, Condition, Asking, Includer)) (2).Part = 0;     -- Where the 'x' is sure to be seen.
   end is_Likely;



   function is_Unseen (the_Include : in Include;   Values   : in Definition_Map;
                                                   is_CPP   : in Boolean;
                                                   Asking   : in Known_Macros;
                                                   Includer : in String) return Boolean
   is
      Condition : constant String := to_String (the_Include.prior_Condition);
   begin
      return         Condition /= ""
             and then doubtful_Parts ("#if " & Condition & LF & "#else" & LF & "x" & LF & "#endif" & LF, is_CPP,
                                      Ahead_of (Values, Condition, Asking, Includer)) (3).Part = 0;     -- Where the 'x' is sure to be seen.
   end is_Unseen;



   function hiding_Names (the_Include : in Include) return Name_Set
   is
   begin
      return Names_of (to_String (the_Include.hiding_Macros));
   end hiding_Names;



   function hiding_Names (the_Header : in Item;   Macro : in String) return Name_Set
   is
   begin
      return (if the_Header.sure_Hiding.contains (Macro) then Names_of (the_Header.sure_Hiding (Macro))
                                                         else Name_Sets.empty_Set);
   end hiding_Names;



   function is_Plain (the_Header : in Item;   Macro : in String) return Boolean
   is
   begin
      return not (        the_Header.sure_Hiding.contains (Macro)
                  and then Index (the_Header.sure_Hiding (Macro), "?") /= 0);
   end is_Plain;



   function hides (Macro : in String;   the_Include : in Include) return Boolean
   is
   begin
      return Index (the_Include.hiding_Macros, " " & Macro & " ") /= 0;
   end hides;



   function given_Macros (the_Header : in Item;   Include : in Positive) return Definition_Map
   is
      Result : Definition_Map;
   begin
      for Each in the_Header.given_Definitions.iterate
      loop
         for Definition of the_Header.given_Definitions (Each)
         loop
            if Include in Definition.First .. Definition.Last
            then
               Result.insert (given_Definition_Maps.Key (Each), to_String (Definition.Text));
               exit;
            end if;
         end loop;
      end loop;

      return Result;
   end given_Macros;



   function given_Macros (the_Header : in Item;   Include : in Positive;
                                                   Names   : in Name_Set) return Definition_Map
   is
      use type ada.Containers.Count_Type;

      Result : Definition_Map;


      procedure take (Name : in String;   Definitions : in given_Definition_Vectors.Vector)
      is
      begin
         for Each of Definitions
         loop
            if Include in Each.First .. Each.Last
            then
               Result.insert (Name, to_String (Each.Text));
               exit;
            end if;
         end loop;
      end take;

   begin
      if the_Header.given_Definitions.Length < Names.Length     -- Go over the fewer.
      then
         for Each in the_Header.given_Definitions.iterate
         loop
            if Names.contains (given_Definition_Maps.Key (Each))
            then
               take (given_Definition_Maps.Key (Each), the_Header.given_Definitions (Each));
            end if;
         end loop;

      else
         for Name of Names
         loop
            if the_Header.given_Definitions.contains (Name)
            then
               take (Name, the_Header.given_Definitions (Name));
            end if;
         end loop;
      end if;

      return Result;
   end given_Macros;



   ------------
   --- As seen
   --

   function line_Count (Text : in String) return Positive
   is (ada.Strings.fixed.Count (Text, [1 => LF]) + 1);



   function bracketed_Names (Text : in String;   Quoted : in Boolean := False) return Name_Set
   --
   -- The names in angle brackets of each '#include' of the Text, a header without its comments,
   -- and of each '__has_include', as of '#include <chrono>' and '__has_include (<version>)',
   -- of headers which may be of the compiler's C++ library (Known_Macros.Library), and those in
   -- quotes too, where Quoted ('#include "chrono"').
   --
   is
      Result : Name_Set;
      First  : Positive := Text'First;
      Last   : Natural;


      procedure add_After (From : in Positive)
      --
      -- Adds the name in angle brackets which begins at or after From, past blanks, if any.
      --
      is
         Start : constant Natural := Index (Text (From .. Text'Last), Blanks, Test => ada.Strings.Outside);
      begin
         if         Start /= 0
           and then (Text (Start) = '<' or else (Quoted and then Text (Start) = '"'))
         then
            declare
               Close : constant Natural := Index (Text (Start + 1 .. Text'Last), (if Text (Start) = '<' then ">" else """"));
               Line  : constant Natural := Index (Text (Start + 1 .. Text'Last), [1 => LF]);
            begin
               if         Close > Start + 1
                 and then (Line = 0 or else Close < Line)
               then
                  Result.include (Text (Start + 1 .. Close - 1));
               end if;
            end;
         end if;
      end add_After;

   begin
      while First <= Text'Last
      loop
         Last := Index (Text (First .. Text'Last), [1 => LF]);
         Last := (if Last = 0 then Text'Last else Last - 1);

         declare
            Start : constant Natural := Index (Text (First .. Last), Blanks, Test => ada.Strings.Outside);
         begin
            if         Start /= 0
              and then Text (Start) = '#'
            then
               declare
                  Word_First : constant Natural := Index (Text (Start + 1 .. Last), Blanks, Test => ada.Strings.Outside);
                  Word       : constant String  := (if Word_First = 0 then "" else first_Word (Text (Word_First .. Last)));
               begin
                  if Word = "include"
                  then
                     add_After (Word_First + Word'Length);

                  elsif Word in "if" | "elif"
                  then
                     declare
                        From  : Positive := Word_First;
                        Found : Natural;
                     begin
                        loop
                           Found := Index (Text (From .. Last), "__has_include");
                           exit when Found = 0;

                           declare
                              After : constant Positive := Found + 13;
                              Open  : constant Natural  := (if After > Last then 0
                                                            else Index (Text (After .. Last), Blanks, Test => ada.Strings.Outside));
                           begin
                              if         Open /= 0
                                and then Text (Open) = '('
                                and then Open < Last
                              then
                                 add_After (Open + 1);
                              end if;

                              exit when After > Last;
                              From := After;
                           end;
                        end loop;
                     end;
                  end if;
               end;
            end if;
         end;

         First := Last + 2;
      end loop;

      return Result;
   end bracketed_Names;


   function asks_Library (Text : in String) return Boolean
   --
   -- Whether the Text names a macro of the compiler's C++ library ('__cpp_lib_chrono', or one of
   -- its own, '_GLIBCXX_VECTOR', since swig4ada 47c0f533; not '__GLIBCXX__', which it defines
   -- from the start) or asks '__has_include', in one pass, as two searches of each header which
   -- is read as seen made drafting take 1% longer.
   --
   is
      Rest : Natural;
   begin
      for Each in Text'First .. Text'Last - 8
      loop
         if Text (Each) = '_'
         then
            if Text (Each + 1) = '_'
            then
               Rest := Text'Last - Each - 1;

               if        (Rest >= 7  and then Text (Each + 2 .. Each + 8)  = "cpp_lib")
                 or else (Rest >= 11 and then Text (Each + 2 .. Each + 12) = "has_include")
               then
                  return True;
               end if;

            elsif    Text (Each + 1 .. Each + 7) = "GLIBCXX"
              and then (Each = Text'First or else Text (Each - 1) /= '_')
            then
               return True;
            end if;
         end if;
      end loop;

      return False;
   end asks_Library;



   type query_Operator is (no_Operator, of_Standard, of_GCC);

   function Operator_of (Name : in String) return query_Operator
   --
   -- Of which kind the Name is of the operators by which a header asks the compiler what it has,
   -- which swig4ada defines (Known_Macros.Queries): those of the standards, which it defines
   -- always, or gcc's own, which it defines where '__GNUC__' is.
   --
   is (if    Name in "__has_include" | "__has_include_next" | "__has_cpp_attribute" | "__has_c_attribute" then of_Standard
       elsif Name in "__has_attribute" | "__has_builtin" | "__has_feature" | "__has_extension"           then of_GCC
       else                                                                                                   no_Operator);


   Known_Question : constant String := "defined (__has_include)";     -- Whether swig4ada knows the operators at all.


   function Questions_in (Text : in String) return Name_Set
   --
   -- Those which the conditions of the Text, a header without its comments, ask by the operators
   -- which swig4ada answers of the Queries (but '__has_include' and '__has_include_next', which
   -- are worked out here), as Known_Macros.Queries has them: '__has_cpp_attribute (gnu::cold)'
   -- of '__has_cpp_attribute (gnu :: cold)'.
   --
   is
      Result : Name_Set;
      From   : Positive := Text'First;
      Found  : Natural;
   begin
      loop
         Found := Index (Text (From .. Text'Last), "__has_");
         exit when Found = 0;

         declare
            Last : Natural := Found;
         begin
            while Last < Text'Last and then is_Word (Text (Last + 1))
            loop
               Last := Last + 1;
            end loop;

            declare
               Name : constant String  := Text (Found .. Last);
               Open : constant Natural := (if Last = Text'Last then 0
                                           else Index (Text (Last + 1 .. Text'Last), Blanks, Test => ada.Strings.Outside));
            begin
               if         Operator_of (Name) /= no_Operator
                 and then Name not in "__has_include" | "__has_include_next"
                 and then Open /= 0
                 and then Text (Open) = '('
               then
                  declare
                     Close : constant Natural := Index (Text (Open .. Text'Last), ")");
                     Line  : constant Natural := Index (Text (Open .. Text'Last), [1 => LF]);
                  begin
                     if         Close /= 0
                       and then (Line = 0 or else Close < Line)
                     then
                        declare
                           Operand : unbounded_String;
                        begin
                           for Each of Text (Open + 1 .. Close - 1)
                           loop
                              if not ada.Strings.maps.is_In (Each, Blanks)
                              then
                                 append (Operand, Each);
                              end if;
                           end loop;

                           Result.include (Name & " (" & to_String (Operand) & ")");
                        end;
                     end if;
                  end;
               end if;

               From := Last + 1;
            end;
         end;

         exit when From > Text'Last;
      end loop;

      return Result;
   end Questions_in;



   function at_Home (Ahead : in Known_Macros;   Filename : in String) return Known_Macros
   is
      Result : Known_Macros     := Ahead;
      Slash  : constant Natural := Index (Filename, "/", Going => ada.Strings.Backward);
   begin
      Result.Home := to_unbounded_String (if Slash > Filename'First then Filename (Filename'First .. Slash - 1) else "");
      return Result;
   end at_Home;



   function is_Library_On (Ahead : in Known_Macros) return Boolean
   --
   -- Whether swig4ada defines the macros of the compiler's C++ library, as the Ahead have it, in
   -- C++: where it is given '-compiler-macros', which defines '__GNUC__'.
   --
   is (         Ahead.Library /= null
       and then Ahead.Predefined.contains ("__GNUC__")
       and then not Ahead.Undefined.contains ("__GNUC__"));



   function asks_Home (Of_It : in Item;   Ahead : in Known_Macros) return Boolean
   is (        Of_It.tested_Names.contains ("__has_include")
       or else Of_It.tested_Names.contains ("__has_include_next")
       or else (         is_Library_On (Ahead)
                and then (for some Each of Of_It.Includes => Each.is_Quoted)));



   function read_Seen (Text     : in     String;
                       is_CPP   : in     Boolean;
                       Ahead    : in     Known_Macros;
                       Doubtful : in     Boolean;
                       Unseen   :    out Unseen_Lines;
                       Values   : access Definition_Map := null;
                       Unsure   : access Name_Set       := null) return String
   --
   -- That of as_Seen, with the Unseen of unseen_Parts, of each of the line_Count of the Text,
   -- or of doubtful_Parts where Doubtful, and the Values and the Unsure of Reading_of, where
   -- they are asked.
   --
   is
      type Truth is (No, Yes, Maybe);

      function "not" (Right : in Truth) return Truth
      is (case Right is
             when No    => Yes,
             when Yes   => No,
             when Maybe => Maybe);

      function "and" (Left, Right : in Truth) return Truth
      is (if    Left = No  or else  Right = No  then No
          elsif Left = Yes and then Right = Yes then Yes
          else                                       Maybe);

      function "or" (Left, Right : in Truth) return Truth
      is (not ((not Left) and (not Right)));


      Result : String := without_Comments (Text);

      -- Whether each macro which the header defines or undefines is defined, after the latest
      -- '#define' or '#undef' of it which is seen, or may be.
      --
      package Truth_Maps is new ada.Containers.indefinite_ordered_Maps (String, Truth);

      States : Truth_Maps.Map;

      -- The body of each macro without parameters which the header defines where it is sure to
      -- be seen, and has not undefined since, whose value a condition has.
      --
      package Body_Maps is new ada.Containers.indefinite_ordered_Maps (String, String);

      Bodies : Body_Maps.Map;

      -- The headers of the compiler's C++ library which the header names, where swig4ada defines
      -- their macros, as they come, each with those (Known_Macros.Library).
      --
      Library_On : constant Boolean :=          is_CPP     -- Where they may matter, as a condition may test them.
                                       and then is_Library_On (Ahead)
                                       and then asks_Library (Text);
      Library    :          Library_Map;

      -- What swig4ada answers of the questions which the header asks by the operators by which a
      -- header asks the compiler what it has, where it names one (Known_Macros.Queries), under
      -- the standard of the Version, and whether it knows them (since 54040ba4).
      --
      Asking    : constant Boolean := Ahead.Queries /= null and then Index (Result, "__has_") /= 0;
      Version   : constant Natural := (if is_CPP then Ahead.CPP_Version else Ahead.C_Version);
      Answers   :          Answer_Map;
      Operators :          Boolean := False;


      function is_File (Name : in String;   Absolute : in Boolean) return Boolean
      --
      -- Whether a file of the Name, as '__has_include' asks of it, is in the Home or the Folders,
      -- or is that of the Name itself, where it is Absolute and may be.
      --
      is
         use GNAT.OS_Lib;
      begin
         if Name (Name'First) = '/'
         then
            return Absolute and then is_regular_File (Name);
         end if;

         return        (Length (Ahead.Home) /= 0 and then is_regular_File (to_String (Ahead.Home) & "/" & Name))
                or else (for some Folder of Ahead.Folders => is_regular_File (Folder & "/" & Name));
      end is_File;

      -- Of each '#if' which the line is within, the innermost last.
      --
      type Part is
         record
            Seen   : Truth;        -- Whether the part of the '#if', or of its latest '#elif' or '#else', is seen,
            Prior  : Truth;        -- and whether one ahead of that is.
            Line   : Positive;     -- The line of the directive which begins the part,
            Opened : Positive;     -- and that of its '#if'.
         end record;

      package Part_Vectors is new ada.Containers.Vectors (Positive, Part);

      Parts : Part_Vectors.Vector;


      function is_Seen return Truth
      is
         Result : Truth := Yes;
      begin
         for Each of Parts
         loop
            Result := Result and Each.Seen;
         end loop;

         return Result;
      end is_Seen;


      function outer_Unseen (Last : in Natural) return Unseen_Line
      --
      -- That of the first of the Parts up to the Last which is not seen, or may not be, where
      -- Doubtful.
      --
      is
      begin
         for Each in 1 .. Last
         loop
            if        Parts (Each).Seen = No
              or else (Doubtful and then Parts (Each).Seen = Maybe)
            then
               return (Parts (Each).Line, Parts (Each).Opened);
            end if;
         end loop;

         return (others => 0);
      end outer_Unseen;


      function is_Defined (Name : in String) return Truth
      is
      begin
         if Name = "__cplusplus"
         then
            return (if is_CPP then Yes else No);

         elsif Name = "__STDC_VERSION__"
         then
            return (if not is_CPP and then Ahead.C_Version /= 0 then Yes else No);

         elsif States.contains (Name)
         then
            return States (Name);

         elsif Ahead.Undefined.contains (Name)
         then
            return No;

         elsif     Operators
           and then Operator_of (Name) /= no_Operator
         then
            return (if Operator_of (Name) = of_Standard then Yes else is_Defined ("__GNUC__"));

         elsif is_Own (Name)
         then
            return Yes;

         elsif     not Ahead.is_Whole
           or else Ahead.Names.contains (Name)
           or else (Name'Length >= 4 and then Name (Name'First .. Name'First + 3) = "SWIG")
         then
            return Maybe;

         else
            return No;
         end if;
      end is_Defined;


      function Truth_of (Condition : in String) return Truth
      --
      -- That of the Condition of an '#if' or '#elif'.
      --
      is
         -- A value which is known, or not, as that of a macro which may be defined.
         --
         type Value is
            record
               is_Known : Boolean           := False;
               Number   : Long_Long_Integer := 0;
            end record;

         Unknown : constant Value             := (others => <>);
         Most    : constant Long_Long_Integer := 2 ** 61;     -- Beyond which a value is not worked out, so that none overflows.

         not_Worked : exception;     -- The Condition is one which swig4ada can not work out,
         not_Read   : exception;     -- or one which is not read here.

         package Token_Vectors is new ada.Containers.indefinite_Vectors (Positive, String);

         Tokens : Token_Vectors.Vector;
         Cursor : Positive := 1;


         function Next return String
         is (if Cursor <= Tokens.last_Index then Tokens (Cursor) else "");


         function to_Value (Number : in Long_Long_Integer) return Value
         is (if abs Number > Most then Unknown else (True, Number));


         function Number_of (Token : in String) return Value
         --
         -- As '1300', '201103L' or '0x7F', or '017' in octal.
         --
         is
            First  : Positive          := Token'First;
            Last   : Natural           := Token'Last;
            Base   : Long_Long_Integer := 10;
            Result : Long_Long_Integer := 0;
         begin
            while Last > First and then Token (Last) in 'u' | 'U' | 'l' | 'L'
            loop
               Last := Last - 1;
            end loop;

            if         Last > First + 1
              and then Token (First + 1) in 'x' | 'X'
            then
               Base  := 16;
               First := First + 2;

            elsif     Last > First
              and then Token (First) = '0'
            then
               Base  := 8;
               First := First + 1;
            end if;

            for Each of Token (First .. Last)
            loop
               declare
                  Digit : constant Long_Long_Integer := (case Each is
                                                            when '0' .. '9' => Character'Pos (Each) - Character'Pos ('0'),
                                                            when 'a' .. 'f' => Character'Pos (Each) - Character'Pos ('a') + 10,
                                                            when 'A' .. 'F' => Character'Pos (Each) - Character'Pos ('A') + 10,
                                                            when others     => 99);
               begin
                  if Digit >= Base     -- As of '1e3'.
                  then
                     raise not_Read;
                  end if;

                  if Result > (Most - Digit) / Base
                  then
                     return Unknown;
                  end if;

                  Result := Result * Base + Digit;
               end;
            end loop;

            return (True, Result);
         end Number_of;


         function Character_of (Token : in String) return Value
         --
         -- Of a character constant, as 'A', '\n', 'ab' or L'a', as swig4ada gives it, which is as
         -- gcc does: a plain one of one byte is a 'char', which has a sign, one of several bytes
         -- an 'int' of the last four, and one with a prefix the number of its last character, as
         -- a 'wchar_t' after 'L', and without a sign, of 16, 32 and 8 bits, after 'u', 'U' and
         -- 'u8'. An escape is the byte which it stands for, and a universal character name
         -- ('\u00e9') the bytes of UTF-8 of its character, where the constant has no prefix.
         --
         is
            Quote  : constant Positive := Index (Token, "'");
            Prefix : constant String   := Token (Token'First .. Quote - 1);
            Last   : constant Natural  := (if Token (Token'Last) = ''' and then Token'Last > Quote then Token'Last - 1
                                                                                                 else Token'Last);
            Codes  : array (1 .. Token'Length) of Long_Long_Integer;     -- Of its bytes, or of its characters where it has a Prefix.
            Count  : Natural  := 0;
            Each   : Positive := Quote + 1;


            procedure add (Code : in Long_Long_Integer)
            is
            begin
               Count         := Count + 1;
               Codes (Count) := Code;
            end add;


            procedure add_Character (Code : in Long_Long_Integer)
            --
            -- As its bytes of UTF-8, where the constant has no Prefix.
            --
            is
            begin
               if    Prefix /= "" or else Code < 16#80#
               then
                  add (Code);

               elsif Code < 16#800#
               then
                  add (16#C0# + Code / 64);
                  add (16#80# + Code mod 64);

               elsif Code < 16#10000#
               then
                  add (16#E0# + Code / 4096);
                  add (16#80# + Code / 64 mod 64);
                  add (16#80# + Code mod 64);

               else
                  add (16#F0# + Code / 262144 mod 8);
                  add (16#80# + Code / 4096 mod 64);
                  add (16#80# + Code / 64 mod 64);
                  add (16#80# + Code mod 64);
               end if;
            end add_Character;


            function Digit_of (Item : in Character) return Natural
            is (case Item is
                   when '0' .. '9' => Character'Pos (Item) - Character'Pos ('0'),
                   when 'a' .. 'f' => Character'Pos (Item) - Character'Pos ('a') + 10,
                   when 'A' .. 'F' => Character'Pos (Item) - Character'Pos ('A') + 10,
                   when others     => 16);

         begin
            while Each <= Last
            loop
               if Token (Each) = '\' and then Each < Last
               then
                  Each := Each + 1;

                  case Token (Each)
                  is
                     when '0' .. '7' =>     -- Of up to three octal figures.
                        declare
                           Code    : Long_Long_Integer := 0;
                           Figures : Natural           := 0;
                        begin
                           while Each <= Last and then Figures < 3 and then Token (Each) in '0' .. '7'
                           loop
                              Code    := Code * 8 + Long_Long_Integer (Digit_of (Token (Each)));
                              Figures := Figures + 1;
                              Each    := Each + 1;
                           end loop;

                           add (Code mod 256);
                        end;

                     when 'x' | 'u' | 'U' =>     -- Of hexadecimal figures, any number of them, four or eight.
                        declare
                           Kind    : constant Character         := Token (Each);
                           Longest : constant Natural           := (case Kind is
                                                                       when 'u'    => 4,
                                                                       when 'U'    => 8,
                                                                       when others => Natural'Last);
                           Code    :          Long_Long_Integer := 0;
                           Figures :          Natural           := 0;
                        begin
                           Each := Each + 1;

                           while Each <= Last and then Figures < Longest and then Digit_of (Token (Each)) < 16
                           loop
                              Code    := (Code * 16 + Long_Long_Integer (Digit_of (Token (Each)))) mod 2 ** 32;
                              Figures := Figures + 1;
                              Each    := Each + 1;
                           end loop;

                           if Kind = 'x'
                           then
                              add (Code mod 256);
                           else
                              add_Character (Code);
                           end if;
                        end;

                     when others =>
                        add (case Token (Each) is
                                when 'n'    => 10,
                                when 't'    =>  9,
                                when 'v'    => 11,
                                when 'b'    =>  8,
                                when 'r'    => 13,
                                when 'f'    => 12,
                                when 'a'    =>  7,
                                when 'e'    => 27,
                                when others => Character'Pos (Token (Each)));
                        Each := Each + 1;
                  end case;

               elsif Prefix /= "" and then Character'Pos (Token (Each)) >= 16#C0#     -- A character of UTF-8, of several bytes.
               then
                  declare
                     Lead  : constant Natural := Character'Pos (Token (Each));
                     Bytes : constant Positive := (if Lead >= 16#F0# then 4 elsif Lead >= 16#E0# then 3 else 2);
                     Code  : Long_Long_Integer := Long_Long_Integer (Lead mod 2 ** (7 - Bytes));
                  begin
                     for Next in Each + 1 .. Natural'Min (Each + Bytes - 1, Last)
                     loop
                        Code := Code * 64 + Long_Long_Integer (Character'Pos (Token (Next)) mod 64);
                     end loop;

                     add (Code);
                     Each := Each + Bytes;
                  end;

               else
                  add (Character'Pos (Token (Each)));
                  Each := Each + 1;
               end if;
            end loop;

            if Count = 0
            then
               raise not_Read;     -- As ''.
            end if;

            if Prefix = ""
            then
               if Count = 1
               then
                  return (True, (if Codes (1) > 127 then Codes (1) - 256 else Codes (1)));
               end if;

               declare
                  Result : Long_Long_Integer := 0;
               begin
                  for Each in Integer'Max (1, Count - 3) .. Count
                  loop
                     Result := Result * 256 + Codes (Each);
                  end loop;

                  return (True, (if Result >= 2 ** 31 then Result - 2 ** 32 else Result));
               end;
            end if;

            declare
               Code : constant Long_Long_Integer := Codes (Count);
            begin
               return (True, (if    Prefix = "L"  then (if Code mod 2 ** 32 >= 2 ** 31 then Code mod 2 ** 32 - 2 ** 32 else Code mod 2 ** 32)
                              elsif Prefix = "u"  then Code mod 2 ** 16
                              elsif Prefix = "u8" then Code mod 2 ** 8
                              else                     Code mod 2 ** 32));
            end;
         end Character_of;


         function parse_Expression return Value;


         function included_Answer (Operator : in String;   Pieces : in Token_Vectors.Vector) return Value
         --
         -- That which swig4ada gives '__has_include', or '__has_include_next', the Operator, of the
         -- Pieces within its brackets: '<', 'sys', '/', 'types', '.', 'h' and '>', or a name in
         -- quotes. 1 of a header of the compiler's C++ library, where swig4ada knows its macros
         -- (Library_On), found or not, but of '__has_include_next', and of a file of the Home or
         -- the Folders; a value which is not known of one which '__has_include_next' finds there,
         -- as it looks only in the folders after that of the header, and of one which is not
         -- found where the Home is not known; else 0.
         --
         is
            Only      : constant String  := (if Natural (Pieces.Length) = 1 then Pieces.first_Element else "");
            is_Quoted : constant Boolean :=         Only'Length >= 2
                                            and then Only (Only'First) = '"';
            Name      :          unbounded_String;
         begin
            if is_Quoted
            then
               Name := to_unbounded_String (Only (Only'First + 1 .. Only'Last - 1));

            elsif     Natural (Pieces.Length) >= 2
              and then Pieces.first_Element = "<"
              and then Pieces.last_Element  = ">"
            then
               for Each in Pieces.first_Index + 1 .. Pieces.last_Index - 1
               loop
                  append (Name, Pieces (Each));
               end loop;

            else
               return Unknown;     -- As of a macro, which swig4ada does not expand there.
            end if;

            if Length (Name) = 0
            then
               return (True, 0);     -- As swig4ada gives it, with its warning 202.
            end if;

            declare
               File    : constant String  := to_String (Name);
               is_Next : constant Boolean := Operator = "__has_include_next";
            begin
               if         not is_Next
                 and then Library_On
                 and then is_Defined ("__GNUC__") = Yes
                 and then Library.contains (File)
               then
                  return (True, 1);

               elsif is_File (File, Absolute => not is_Next)
               then
                  return (if is_Next then Unknown else (True, 1));

               elsif Length (Ahead.Home) = 0
               then
                  return Unknown;
               end if;

               return (True, 0);
            end;
         end included_Answer;


         function Answer_of (Operator : in String) return Value
         --
         -- That which swig4ada gives the Operator, and the question within the brackets which are
         -- Next, as the Answers have it (Known_Macros.Queries): 0 of one which is not of the form
         -- which the Operator takes, a name or, of an attribute, a name in a scope, as swig4ada
         -- gives it, with its warning 202; and a value which is not known where it names a macro
         -- which may be defined, which swig4ada would expand.
         --
         is
            Pieces : Token_Vectors.Vector;     -- Those within the brackets.
            Depth  : Natural := 0;


            function is_Name (Piece : in String) return Boolean
            is (is_Word (Piece (Piece'First)) and then Piece (Piece'First) not in '0' .. '9');

         begin
            Cursor := Cursor + 1;     -- Past the '('.

            loop
               declare
                  Piece : constant String := Next;
               begin
                  if    Piece = ""                     then   raise not_Read;
                  elsif Piece = ")" and then Depth = 0 then   exit;
                  elsif Piece = "("                    then   Depth := Depth + 1;
                  elsif Piece = ")"                    then   Depth := Depth - 1;
                  end if;

                  Pieces.append (Piece);
                  Cursor := Cursor + 1;
               end;
            end loop;

            Cursor := Cursor + 1;     -- Past the ')'.

            if Operator in "__has_include" | "__has_include_next"
            then
               return included_Answer (Operator, Pieces);
            end if;

            if not (case Natural (Pieces.Length) is
                       when 1      =>          is_Name (Pieces (1)),
                       when 4      =>          Operator in "__has_attribute" | "__has_cpp_attribute" | "__has_c_attribute"
                                      and then is_Name (Pieces (1))
                                      and then Pieces (2) = ":"
                                      and then Pieces (3) = ":"
                                      and then is_Name (Pieces (4)),
                       when others => False)
            then
               return (True, 0);
            end if;

            declare
               Operand : unbounded_String;
            begin
               for Each of Pieces
               loop
                  if         is_Name (Each)
                    and then is_Defined (Each) /= No
                  then
                     return Unknown;
                  end if;

                  append (Operand, Each);
               end loop;

               declare
                  Question : constant String := Operator & " (" & to_String (Operand) & ")";
               begin
                  if not Answers.contains (Question)     -- As one of a macro's body, which the text has not as it is.
                  then
                     for Each in Ahead.Queries (Name_Sets.to_Set (Question), is_CPP, Version).iterate
                     loop
                        Answers.include (Answer_Maps.Key (Each), Answer_Maps.Element (Each));
                     end loop;
                  end if;

                  return (if Answers.contains (Question) then to_Value (Answers (Question)) else Unknown);
               end;
            end;
         end Answer_of;


         function parse_Primary return Value
         is
            Token : constant String := Next;
         begin
            if Token = ""
            then
               raise not_Read;
            end if;

            Cursor := Cursor + 1;

            if Token = "("
            then
               declare
                  Result : constant Value := parse_Expression;
               begin
                  if Next /= ")"
                  then
                     raise not_Read;
                  end if;

                  Cursor := Cursor + 1;
                  return Result;
               end;

            elsif Token = "defined"
            then
               declare
                  in_Parentheses : constant Boolean := Next = "(";
               begin
                  if in_Parentheses
                  then
                     Cursor := Cursor + 1;
                  end if;

                  declare
                     Name : constant String := Next;
                  begin
                     if        Name = ""
                       or else not is_Word (Name (Name'First))
                     then
                        raise not_Read;
                     end if;

                     Cursor := Cursor + 1;

                     if in_Parentheses
                     then
                        if Next /= ")"
                        then
                           raise not_Read;
                        end if;

                        Cursor := Cursor + 1;
                     end if;

                     return (case is_Defined (Name) is
                                when Yes   => (True, 1),
                                when No    => (True, 0),
                                when Maybe => Unknown);
                  end;
               end;

            elsif Index (Token, "'") /= 0
            then
               return Character_of (Token);

            elsif Token (Token'First) in '0' .. '9'
            then
               return Number_of (Token);

            elsif is_Word (Token (Token'First))
            then
               if         Token = "__has_include"     -- Of a header of the compiler's C++ library, which swig4ada takes for one which is there.
                 and then Library_On
                 and then is_Defined ("__GNUC__") = Yes
                 and then Next = "("
                 and then Cursor + 1 <= Tokens.last_Index
                 and then Tokens (Cursor + 1) = "<"
               then
                  declare
                     Asked : unbounded_String;
                     Each  : Positive := Cursor + 2;
                  begin
                     while Each <= Tokens.last_Index and then Tokens (Each) /= ">"
                     loop
                        append (Asked, Tokens (Each));
                        Each := Each + 1;
                     end loop;

                     if         Each < Tokens.last_Index
                       and then Tokens (Each + 1) = ")"
                       and then Library.contains (to_String (Asked))
                     then
                        Cursor := Each + 2;
                        return (True, 1);
                     end if;
                  end;
               end if;

               if         Next = "("     -- An operator by which a header asks the compiler what it has, as swig4ada answers it.
                 and then Operator_of (Token) /= no_Operator
                 and then not States.contains (Token)     -- Not a macro of its name, which takes its place.
                 and then is_Defined (Token) = Yes
               then
                  return Answer_of (Token);
               end if;

               if Next = "("     -- A macro of parameters.
               then
                  if is_Defined (Token) = No
                  then
                     raise not_Worked;
                  end if;

                  declare
                     Depth : Natural := 0;
                  begin
                     loop
                        if    Next = ""  then   raise not_Read;
                        elsif Next = "(" then   Depth := Depth + 1;
                        elsif Next = ")" then   Depth := Depth - 1;
                        end if;

                        Cursor := Cursor + 1;
                        exit when Depth = 0;
                     end loop;
                  end;

                  return Unknown;
               end if;

               if         Token = "__cplusplus"
                 and then is_CPP
               then
                  return (True, Long_Long_Integer (Ahead.CPP_Version));

               elsif     Token = "__STDC_VERSION__"
                 and then is_Defined (Token) = Yes
               then
                  return (True, Long_Long_Integer (Ahead.C_Version));

               elsif     Token = "true"     -- Which only C++ knows, as a name of its own.
                 and then is_CPP
               then
                  return (True, 1);

               elsif     Token in "SWIG" | "__STDC__"
                 and then is_Defined (Token) = Yes
               then
                  return (True, 1);
               end if;

               return (if is_Defined (Token) = No then (True, 0) else Unknown);

            elsif Token (Token'First) = '"'     -- A string, which is no value.
            then
               raise not_Worked;
            end if;

            raise not_Read;
         end parse_Primary;


         function parse_Unary return Value
         is
            Token : constant String := Next;
         begin
            if Token not in "!" | "~" | "-" | "+"
            then
               return parse_Primary;
            end if;

            Cursor := Cursor + 1;

            declare
               Right : constant Value := parse_Unary;
            begin
               if not Right.is_Known
               then
                  return Unknown;
               end if;

               return (if    Token = "!" then (True, (if Right.Number = 0 then 1 else 0))
                       elsif Token = "~" then (True, -Right.Number - 1)
                       elsif Token = "-" then (True, -Right.Number)
                       else                   Right);
            end;
         end parse_Unary;


         function Level_of (Operator : in String) return Natural
         --
         -- Of the precedence of the binary Operator, from 1 for '||', or 0 where it is none.
         --
         is (if    Operator = "||"                      then  1
             elsif Operator = "&&"                      then  2
             elsif Operator = "|"                       then  3
             elsif Operator = "^"                       then  4
             elsif Operator = "&"                       then  5
             elsif Operator in "==" | "!="              then  6
             elsif Operator in "<"  | ">" | "<=" | ">=" then  7
             elsif Operator in "<<" | ">>"              then  8
             elsif Operator in "+"  | "-"               then  9
             elsif Operator in "*"  | "/" | "%"         then 10
             else                                             0);


         use type interfaces.Unsigned_64;

         function to_Bits   is new ada.unchecked_Conversion (Long_Long_Integer,     interfaces.Unsigned_64);
         function to_Number is new ada.unchecked_Conversion (interfaces.Unsigned_64, Long_Long_Integer);


         function shifted (Number : in Long_Long_Integer;   By : in Long_Long_Integer) return Value
         --
         -- The Number shifted left By so many bits, or right where By is negative, as gcc's
         -- preprocessor shifts it: right, with its sign, and to 0 or -1 by a count beyond its bits.
         --
         is
         begin
            if By >= 0
            then
               return (if    Number = 0                                                   then (True, 0)
                       elsif By >= 62 or else abs Number > Most / 2 ** Natural (By)       then Unknown
                       else                                                                    to_Value (Number * 2 ** Natural (By)));
            end if;

            return (if -By >= 63 then (True, (if Number < 0 then -1 else 0))
                    else              (True, to_Number (interfaces.shift_Right_arithmetic (to_Bits (Number), Natural (-By)))));
         end shifted;


         function applied (Operator : in String;   Left, Right : in Value) return Value
         is
            A : Long_Long_Integer renames Left .Number;
            B : Long_Long_Integer renames Right.Number;
         begin
            if Operator = "||"
            then
               return (if         (Left .is_Known and then A /= 0)
                          or else (Right.is_Known and then B /= 0) then (True, 1)
                       elsif Left.is_Known and then Right.is_Known then (True, 0)
                       else                                             Unknown);

            elsif Operator = "&&"
            then
               return (if         (Left .is_Known and then A = 0)
                          or else (Right.is_Known and then B = 0)  then (True, 0)
                       elsif Left.is_Known and then Right.is_Known then (True, 1)
                       else                                             Unknown);

            elsif not (Left.is_Known and then Right.is_Known)
            then
               return Unknown;
            end if;

            return (if    Operator = "==" then (True, Boolean'Pos (A =  B))
                    elsif Operator = "!=" then (True, Boolean'Pos (A /= B))
                    elsif Operator = "<"  then (True, Boolean'Pos (A <  B))
                    elsif Operator = ">"  then (True, Boolean'Pos (A >  B))
                    elsif Operator = "<=" then (True, Boolean'Pos (A <= B))
                    elsif Operator = ">=" then (True, Boolean'Pos (A >= B))
                    elsif Operator = "+"  then to_Value (A + B)
                    elsif Operator = "-"  then to_Value (A - B)
                    elsif Operator = "*"  then (if A /= 0 and then abs B > Most / abs A then Unknown else to_Value (A * B))
                    elsif Operator = "&"  then to_Value (to_Number (to_Bits (A) and to_Bits (B)))
                    elsif Operator = "|"  then to_Value (to_Number (to_Bits (A) or  to_Bits (B)))
                    elsif Operator = "^"  then to_Value (to_Number (to_Bits (A) xor to_Bits (B)))
                    elsif Operator = "<<" then shifted (A, By =>  B)
                    elsif Operator = ">>" then shifted (A, By => -B)
                    elsif B = 0           then Unknown     -- A division by zero, which swig4ada refuses, but where a '&&' or a '||' decides without it.
                    elsif Operator = "/"  then (True, A / B)
                    elsif Operator = "%"  then (True, A rem B)
                    else                       Unknown);
         end applied;


         function parse_Binary (Least : in Positive) return Value
         --
         -- Of the operators of the Least level and above, from the left.
         --
         is
            Result : Value := parse_Unary;
         begin
            loop
               declare
                  Operator : constant String  := Next;
                  Level    : constant Natural := Level_of (Operator);
               begin
                  exit when Level < Least;

                  Cursor := Cursor + 1;
                  Result := applied (Operator, Result, parse_Binary (Level + 1));
               end;
            end loop;

            return Result;
         end parse_Binary;


         function parse_Conditional return Value
         --
         -- Of the conditional operator too, whose condition decides which operand is its value,
         -- else both, where they have the same.
         --
         is
            Condition : constant Value := parse_Binary (1);
         begin
            if Next /= "?"
            then
               return Condition;
            end if;

            Cursor := Cursor + 1;

            declare
               if_True : constant Value := parse_Expression;
            begin
               if Next /= ":"
               then
                  raise not_Read;
               end if;

               Cursor := Cursor + 1;

               declare
                  if_False : constant Value := parse_Conditional;
               begin
                  return (if    Condition.is_Known  then (if Condition.Number /= 0 then if_True else if_False)
                          elsif if_True = if_False then if_True
                          else                          Unknown);
               end;
            end;
         end parse_Conditional;


         function parse_Expression return Value
         --
         -- Of the comma operator too, whose value is that of what follows it.
         --
         is
            Result : Value := parse_Conditional;
         begin
            while Next = ","
            loop
               Cursor := Cursor + 1;
               Result := parse_Conditional;
            end loop;

            return Result;
         end parse_Expression;


         procedure add_Tokens (Text : in String;   Expanding : in Name_Set)
         --
         -- Those of the Text, where a macro of the Bodies is replaced by those of its body, as the
         -- preprocessor expands it, but not one which is being Expanded, nor the name after a
         -- 'defined'.
         --
         is
            Each : Positive := Text'First;
         begin
            while Each <= Text'Last
            loop
               if Text (Each) in ' ' | HT | CR | LF
               then
                  Each := Each + 1;

               elsif is_Word (Text (Each))
               then
                  declare
                     Word : constant String  := first_Word (Text (Each .. Text'Last));
                     Last : constant Natural := Tokens.last_Index;
                     Next : constant Natural := Each + Word'Length;
                  begin
                     if         Word in "L" | "u" | "U" | "u8"     -- The prefix of a character constant, as of L'a'.
                       and then Next <= Text'Last
                       and then Text (Next) = '''
                     then
                        Tokens.append (Text (Each .. literal_End (Text, From => Next)));
                        Each := literal_End (Text, From => Next) + 1;

                     elsif      Bodies.contains (Word)
                       and then not Expanding.contains (Word)
                       and then not (         Last >= 1
                                     and then (        Tokens (Last) = "defined"
                                               or else (Last >= 2 and then Tokens (Last) = "(" and then Tokens (Last - 1) = "defined")))
                     then
                        declare
                           Inner : Name_Set := Expanding;
                        begin
                           Inner.insert (Word);
                           add_Tokens (Bodies (Word), Inner);
                        end;

                        Each := Next;
                     else
                        Tokens.append (Word);
                        Each := Next;
                     end if;
                  end;

               elsif Text (Each) = '''     -- A character constant, which is kept whole.
               then
                  Tokens.append (Text (Each .. literal_End (Text, From => Each)));
                  Each := literal_End (Text, From => Each) + 1;

               elsif Text (Each) = '"'     -- A string, which is kept whole, as '__has_include' may ask of a file by it.
               then
                  Tokens.append (Text (Each .. literal_End (Text, From => Each)));
                  Each := literal_End (Text, From => Each) + 1;

               elsif     Each < Text'Last
                 and then Text (Each .. Each + 1) in "&&" | "||" | "==" | "!=" | "<=" | ">=" | "<<" | ">>"
               then
                  Tokens.append (Text (Each .. Each + 1));
                  Each := Each + 2;

               else
                  Tokens.append (String' [1 => Text (Each)]);
                  Each := Each + 1;
               end if;
            end loop;
         end add_Tokens;

      begin
         add_Tokens (Condition, Expanding => Name_Sets.empty_Set);

         declare
            Result : constant Value := parse_Expression;
         begin
            if Cursor <= Tokens.last_Index
            then
               raise not_Read;
            end if;

            return (if    not Result.is_Known then Maybe
                    elsif Result.Number /= 0  then Yes
                    else                           No);
         end;

      exception
         when not_Worked =>
            return No;

         when not_Read =>
            return Maybe;
      end Truth_of;


      procedure read_Directive (Line : in String;   Seen : in Truth;
                                                    Number : in Positive)
      --
      -- The Line, of that Number, is without its '#', and is Seen or not, as the parts which it
      -- is within are.
      --
      is
         Trimmed   : constant String := trim (Line, Blanks, Blanks);
         Directive : constant String := first_Word (Trimmed);
         Rest      : constant String := trim (Trimmed (Trimmed'First + Directive'Length .. Trimmed'Last), Blanks, Blanks);
         Name      : constant String := first_Word (Rest);
      begin
         if Directive in "if" | "ifdef" | "ifndef"
         then
            Parts.append (Part' (Seen   => (if    Directive = "if"    then Truth_of   (Rest)
                                            elsif Directive = "ifdef" then is_Defined (Name)
                                            else                       not is_Defined (Name)),
                                 Prior  => No,
                                 Line   => Number,
                                 Opened => Number));

         elsif         Directive in "elif" | "elifdef" | "elifndef" | "else"
              and then not Parts.is_Empty
         then
            declare
               Latest : constant Part  := Parts.last_Element;
               Prior  : constant Truth := Latest.Prior or Latest.Seen;
            begin
               Parts.replace_Element (Parts.last_Index,
                                      (Seen  => (if    Directive = "else"    then not Prior
                                                 elsif Directive = "elif"    then (not Prior) and Truth_of   (Rest)
                                                 elsif Directive = "elifdef" then (not Prior) and is_Defined (Name)
                                                 else                             (not Prior) and not is_Defined (Name)),
                                       Prior  => Prior,
                                       Line   => Number,
                                       Opened => Latest.Opened));
            end;

         elsif         Directive = "endif"
              and then not Parts.is_Empty
         then
            Parts.delete_Last;

         elsif         Directive = "define"
              and then Seen /= No
         then
            States.include (Name, (if Seen = Yes or else is_Defined (Name) = Yes then Yes else Maybe));

            if         Seen = Yes
              and then Name /= ""
              and then not (Rest'Length > Name'Length and then Rest (Rest'First + Name'Length) = '(')
            then
               Bodies.include (Name, Rest (Rest'First + Name'Length .. Rest'Last));
            else
               Bodies.exclude (Name);
            end if;

         elsif         Directive = "undef"
              and then Seen /= No
         then
            States.include (Name, (if Seen = Yes or else is_Defined (Name) = No then No else Maybe));
            Bodies.exclude (Name);

         elsif         Directive = "include"
              and then Seen /= No
              and then Library_On
              and then is_Defined ("__GNUC__") = Yes
         then
            declare
               Named : constant String := (if    Rest'Length > 2 and then Rest (Rest'First) = '<'
                                           then (if Index (Rest, ">") > Rest'First + 1 then Rest (Rest'First + 1 .. Index (Rest, ">") - 1) else "")
                                           elsif Rest = Name and then Bodies.contains (Name)     -- A computed include, of a macro whose body is the name.
                                           then trim (Bodies (Name), Blanks, Blanks)
                                           elsif     Rest'Length > 2
                                             and then Rest (Rest'First) = '"'
                                             and then Index (Rest, """", From => Rest'First + 1) > Rest'First + 1
                                             and then Length (Ahead.Home) /= 0     -- As swig4ada reads a file of the name beside the header in its place.
                                             and then not is_File (Rest (Rest'First + 1 .. Index (Rest, """", From => Rest'First + 1) - 1), Absolute => True)
                                           then Rest (Rest'First + 1 .. Index (Rest, """", From => Rest'First + 1) - 1)
                                           else "");
               Header : constant String := (if         Rest = Name
                                              and then Named'Length > 2
                                              and then Named (Named'First) = '<'
                                              and then Named (Named'Last)  = '>'
                                            then Named (Named'First + 1 .. Named'Last - 1)
                                            elsif Rest = Name
                                            then ""
                                            else Named);
            begin
               if         Header /= ""
                 and then not Library.contains (Header)     -- As of a computed include, whose name the text does not have.
               then
                  for Each in Ahead.Library (Name_Sets.to_Set (Header), Ahead.CPP_Version, Ahead.Folders).iterate
                  loop
                     Library.include (Library_Maps.Key (Each), Library_Maps.Element (Each));
                  end loop;
               end if;

               if Library.contains (Header)
               then
                  for Each in Library (Header).iterate
                  loop
                     declare
                        Macro      : constant String := Definition_Maps.Key     (Each);
                        Definition : constant String := Definition_Maps.Element (Each);
                     begin
                        if         is_Defined (Macro) /= Yes                  -- As swig4ada leaves one which is defined already,
                          and then not Ahead.Taken_away.contains (Macro)     -- and does not define one which '-U' takes away.
                        then
                           if Seen = Yes
                           then
                              States.include (Macro, Yes);
                              Bodies.include (Macro, Definition (Definition'First + Macro'Length .. Definition'Last));     -- One of the library has but one value under a standard.
                           else
                              States.include (Macro, Maybe);
                              Bodies.exclude (Macro);
                           end if;
                        end if;
                     end;
                  end loop;
               end if;
            end;
         end if;
      end read_Directive;


      First      : Positive := Result'First;
      Last       : Natural;
      text_First : Positive := Text'First;     -- Of the same line of the Text, as the Result keeps the lines where they were,
      text_Last  : Natural;
      Number     : Positive := 1;              -- whose number it is.
      Joined     : Boolean  := False;          -- Whether it goes on from the line before, which ends in a backslash.

   begin
      for Each in Ahead.Predefined.iterate     -- Which are defined as surely as those which the header defines where it is sure to be seen.
      loop
         declare
            Key        : constant String := Definition_Maps.Key     (Each);
            Definition : constant String := Definition_Maps.Element (Each);
         begin
            States.include (Key, Yes);
            Bodies.include (Key, Definition (Definition'First + Key'Length .. Definition'Last));
         end;
      end loop;

      if Library_On
      then
         Library := Ahead.Library (bracketed_Names (Result, Quoted => True), Ahead.CPP_Version, Ahead.Folders);
      end if;

      if Asking
      then
         declare
            Questions : Name_Set := Questions_in (Result);
         begin
            Questions.include (Known_Question);
            Answers   := Ahead.Queries (Questions, is_CPP, Version);
            Operators := Answers.contains (Known_Question) and then Answers (Known_Question) /= 0;
         end;
      end if;

      while First <= Result'Last
      loop
         Last := Index (Result, [1 => LF], From => First);
         Last := (if Last = 0 then Result'Last else Last - 1);

         text_Last := Index (Text, [1 => LF], From => text_First);
         text_Last := (if text_Last = 0 then Text'Last else text_Last - 1);

         declare
            Seen      : constant Truth   := is_Seen;     -- Ahead of the line, whose directive may change it.
            Start     : constant Natural := Index (Result (First .. Last), Blanks, Test => ada.Strings.Outside);
            Directive : constant String  := (if         Start /= 0
                                               and then Result (Start) = '#'
                                             then first_Word (trim (Result (Start + 1 .. Last), Blanks, ada.Strings.maps.Null_Set))
                                             else "");
         begin
            if Number in Unseen'Range
            then
               Unseen (Number) := (if    Joined
                                   then Unseen (Number - 1)
                                   elsif Directive in "elif" | "elifdef" | "elifndef" | "else" | "endif"     -- Of those around its own '#if'.
                                   then outer_Unseen (Natural'Max (Parts.last_Index - 1, 0))
                                   else outer_Unseen (Parts.last_Index));
            end if;

            if Start /= 0 and then Result (Start) = '#'
            then
               read_Directive (Result (Start + 1 .. Last), Seen, Number);
            end if;

            if Seen = No
            then
               Result (First .. Last) := [others => ' '];
            end if;
         end;

         declare
            Line : constant String := trim (Text (text_First .. text_Last), ada.Strings.maps.Null_Set, ada.Strings.maps.to_Set (CR));
         begin
            Joined := Line /= "" and then Line (Line'Last) = '\';
         end;

         First      := Last      + 2;
         text_First := text_Last + 2;
         Number     := Number    + 1;
      end loop;

      if Values /= null
      then
         for Each in States.iterate
         loop
            declare
               Name  : constant String := Truth_Maps.Key (Each);
               State : constant Truth  := Truth_Maps.Element (Each);
            begin
               if State = No
               then
                  Values.include (Name, "");

               elsif     State = Yes
                 and then Bodies.contains (Name)
                 and then not (         Ahead.Predefined.contains (Name)
                               and then Ahead.Predefined (Name) = Name & Bodies (Name))
               then
                  Values.include (Name, Name & Bodies (Name));
               end if;
            end;
         end loop;
      end if;

      if Unsure /= null
      then
         for Each in States.iterate
         loop
            if        Truth_Maps.Element (Each) = Maybe
              or else (         Truth_Maps.Element (Each) = Yes
                       and then not Bodies.contains (Truth_Maps.Key (Each)))     -- As of parameters.
            then
               Unsure.include (Truth_Maps.Key (Each));
            end if;
         end loop;
      end if;

      return Result;
   end read_Seen;



   function as_Seen (Text : in String;   is_CPP : in Boolean;
                                         Ahead  : in Known_Macros) return String
   is
      Unseen : Unseen_Lines (1 .. line_Count (Text));
   begin
      return read_Seen (Text, is_CPP, Ahead, Doubtful => False, Unseen => Unseen);
   end as_Seen;



   function unseen_Parts (Text : in String;   is_CPP : in Boolean;
                                              Ahead  : in Known_Macros) return Unseen_Lines
   is
      Result : Unseen_Lines (1 .. line_Count (Text));
      Seen   : constant String := read_Seen (Text, is_CPP, Ahead, Doubtful => False, Unseen => Result);
      pragma Unreferenced (Seen);
   begin
      return Result;
   end unseen_Parts;



   function Reading_of (Text : in String;   is_CPP       : in Boolean;
                                            Ahead        : in Known_Macros;
                                            Doubtful_Too : in Boolean := True) return Reading
   is
   begin
      return Result : Reading (line_Count (Text))
      do
         declare
            Values : aliased Definition_Map;
            Unsure : aliased Name_Set;
            Seen   : constant String := read_Seen (Text, is_CPP, Ahead, Doubtful => False, Unseen => Result.Unseen, Values => Values'Access,
                                                                                                                 Unsure => Unsure'Access);
            pragma Unreferenced (Seen);
         begin
            Result.Values := Values;
            Result.Unsure := Unsure;
         end;

         if Doubtful_Too
         then
            declare
               Maybe : constant String := read_Seen (Text, is_CPP, Ahead, Doubtful => True, Unseen => Result.Doubtful);
               pragma Unreferenced (Maybe);
            begin
               null;
            end;
         end if;
      end return;
   end Reading_of;



   function doubtful_Parts (Text : in String;   is_CPP : in Boolean;
                                                Ahead  : in Known_Macros) return Unseen_Lines
   is
      Result : Unseen_Lines (1 .. line_Count (Text));
      Seen   : constant String := read_Seen (Text, is_CPP, Ahead, Doubtful => True, Unseen => Result);
      pragma Unreferenced (Seen);
   begin
      return Result;
   end doubtful_Parts;



   procedure for_each_seen_Error (Text    : in String;
                                  is_CPP  : in Boolean;
                                  Ahead   : in Known_Macros;
                                  Process : not null access procedure (Line : in Positive))
   --
   -- Gives the line of each '#error' of the Text which swig4ada is sure to see to the Process.
   --
   is
      Unseen : Unseen_Lines (1 .. line_Count (Text));
      Seen   : constant String := read_Seen (Text, is_CPP, Ahead, Doubtful => True, Unseen => Unseen);
      First  : Positive        := Seen'First;
      Last   : Natural;
      Number : Positive        := 1;
   begin
      while First <= Seen'Last
      loop
         Last := Index (Seen, [1 => LF], From => First);
         Last := (if Last = 0 then Seen'Last else Last - 1);

         declare
            Line : constant String := trim (Seen (First .. Last), Blanks, Blanks);
         begin
            if         Unseen (Number).Part = 0
              and then Line'Length > 1
              and then Line (Line'First) = '#'
              and then first_Word (trim (Line (Line'First + 1 .. Line'Last), Blanks, ada.Strings.maps.Null_Set)) = "error"
            then
               Process (Number);
            end if;
         end;

         First  := Last   + 2;
         Number := Number + 1;
      end loop;
   end for_each_seen_Error;



   function seen_Errors (Text : in String;   is_CPP : in Boolean;
                                             Ahead  : in Known_Macros) return Natural
   is
      Result : Natural := 0;

      procedure count (Line : in Positive)
      is
         pragma Unreferenced (Line);
      begin
         Result := Result + 1;
      end count;

   begin
      for_each_seen_Error (Text, is_CPP, Ahead, count'Access);
      return Result;
   end seen_Errors;



   function seen_Error_Tests (Text : in String;   is_CPP : in Boolean;
                                                  Ahead  : in Known_Macros;
                                                  Tests  : in line_Name_Map) return Name_Set
   is
      Result : Name_Set;

      procedure add (Line : in Positive)
      is
      begin
         if Tests.contains (Line)
         then
            Result.union (Tests (Line));
         end if;
      end add;

   begin
      for_each_seen_Error (Text, is_CPP, Ahead, add'Access);
      return Result;
   end seen_Error_Tests;



   function library_Names (Of_It : in Item;   Text : in String;   Ahead : in Known_Macros) return Name_Set
   is
      Result : Name_Set;
      Names  : Name_Set;
   begin
      if is_Library_On (Ahead)
      then
         for Each of Of_It.Includes
         loop
            if         not Each.is_Quoted
              and then Length (Each.Name) /= 0
            then
               Names.include (to_String (Each.Name));
            end if;
         end loop;

         if Of_It.tested_Names.contains ("__has_include")
         then
            Names.union (bracketed_Names (without_Comments (Text)));
         end if;

         for Each of Ahead.Library (Names, Ahead.CPP_Version, Ahead.Folders)
         loop
            for Macro in Each.iterate
            loop
               if not Ahead.Taken_away.contains (Definition_Maps.Key (Macro))     -- As '-U' takes it away.
               then
                  Result.include (Definition_Maps.Key (Macro));
               end if;
            end loop;
         end loop;
      end if;

      return Result;
   end library_Names;



   function with_Bodies (Names : in Name_Set;   Macros : in Definition_Map) return Name_Set
   is
      Result : Name_Set := Names;
      Count  : Natural;


      procedure add_Words (Text : in String)
      --
      -- Those of the Macros which the Text names.
      --
      is
      begin
         for Each of Names_of (Text)
         loop
            if Macros.contains (Each)
            then
               Result.include (Each);
            end if;
         end loop;
      end add_Words;

   begin
      loop
         Count := Natural (Result.Length);

         declare
            So_Far : constant Name_Set := Result;
         begin
            for Each of So_Far
            loop
               if Macros.contains (Each)
               then
                  add_Words (Macros (Each));
               end if;
            end loop;
         end;

         exit when Natural (Result.Length) = Count;
      end loop;

      return Result;
   end with_Bodies;



   function with_Pasted (Names : in Name_Set;   Macros : in Definition_Map) return Name_Set
   is
      Result : Name_Set := Names;
      Done   : Name_Set;     -- Those whose bodies have been read for what they paste.
      Count  : Natural;


      most_Tabled : constant := 2_048;


      procedure add_Prefix (Prefix : in String;   most_Pasted : in Natural)
      --
      -- Those of the Macros whose names begin with the Prefix, where they are at most
      -- most_Pasted, as a prefix which more begin with is shared by several families, as absl's
      -- 'ABSL_LOG_INTERNAL_ ##type'; but those whose names go on from it with a digit in any
      -- case, as a table which a number indexes, as boost's 'BOOST_PP_WHILE_ ## n' pastes each
      -- of BOOST_PP_WHILE_1 to BOOST_PP_WHILE_256.
      --
      is

         Cursor : Definition_Maps.Cursor := Macros.Ceiling (Prefix);
         Pasted : Name_Set;
         Tabled : Name_Set;     -- Of the Pasted, those which go on with a digit.
      begin
         while Definition_Maps.has_Element (Cursor)
         loop
            declare
               Name : constant String := Definition_Maps.Key (Cursor);
            begin
               exit when Name'Length < Prefix'Length
                         or else Name (Name'First .. Name'First + Prefix'Length - 1) /= Prefix
                         or else Natural (Tabled.Length) > most_Tabled;

               if Name'Length > Prefix'Length and then ada.Characters.handling.is_Digit (Name (Name'First + Prefix'Length))
               then
                  Tabled.include (Name);
               end if;

               if Natural (Pasted.Length) <= most_Pasted
               then
                  Pasted.include (Name);
               end if;
            end;

            Definition_Maps.next (Cursor);
         end loop;

         if Natural (Pasted.Length) <= most_Pasted
         then
            Result.union (Pasted);

         elsif Natural (Tabled.Length) <= most_Tabled
         then
            Result.union (Tabled);
         end if;
      end add_Prefix;


      procedure add_Pasted (Definition : in String)
      --
      -- Those of the Macros whose names begin with a word which a '##' follows in the body of
      -- the Definition, but a parameter: '_CCCL_PP_SPLICE_WITH_IMPL ## N' pastes
      -- '_CCCL_PP_SPLICE_WITH_IMPL6' (add_Prefix); and so of a word of the body, but a macro,
      -- which ends in a '_' and is a whole argument of a call, as one which a macro pastes, of a
      -- family of up to most_Tabled.
      --
      is
         Blank      : constant Natural  := Index (Definition, " ");
         Open       : constant Natural  := Index (Definition, "(");
         has_Params : constant Boolean  := Open /= 0 and then (Blank = 0 or else Open < Blank);
         Close      : constant Natural  := (if has_Params then Index (Definition, ")", From => Open) else 0);
         Parameters : constant Name_Set := (if has_Params and then Close /= 0 then Names_of (Definition (Open + 1 .. Close - 1))
                                                                              else Name_Sets.empty_Set);
         Paste      :          Natural  := Index (Definition, "##");
      begin
         while Paste /= 0
         loop
            declare
               Last  : Natural := Paste - 1;
               First : Natural;
            begin
               while Last >= Definition'First and then Definition (Last) = ' '
               loop
                  Last := Last - 1;
               end loop;

               First := Last + 1;

               while First > Definition'First and then is_Word (Definition (First - 1))
               loop
                  First := First - 1;
               end loop;

               if         First <= Last
                 and then not ada.Characters.handling.is_Digit (Definition (First))
                 and then not Parameters.contains (Definition (First .. Last))
               then
                  add_Prefix (Definition (First .. Last), most_Pasted => 64);
               end if;
            end;

            Paste := Index (Definition, "##", From => Paste + 2);
         end loop;

         declare     -- A word which is a whole argument of a call, which a macro may paste, as boost's 'BOOST_PP_CAT (BOOST_PP_REPEAT_CHECK_, ...)'.
            First : Positive := body_First (Definition);
            Last  : Natural;


            function Neighbour (From : in Natural;   Step : in Integer) return Character     -- The first which is not a blank from From.
            is
               At_Now : Integer := From;
            begin
               while At_Now in Definition'Range and then Definition (At_Now) in ' ' | ASCII.HT
               loop
                  At_Now := At_Now + Step;
               end loop;

               return (if At_Now in Definition'Range then Definition (At_Now) else ' ');
            end Neighbour;

         begin
            while First <= Definition'Last
            loop
               if is_Word (Definition (First)) and then (First = Definition'First or else not is_Word (Definition (First - 1)))
               then
                  Last := First;

                  while Last < Definition'Last and then is_Word (Definition (Last + 1))
                  loop
                     Last := Last + 1;
                  end loop;

                  if         Definition (Last) = '_'
                    and then (for some Each of Definition (First .. Last) => ada.Characters.handling.is_Letter (Each))     -- Not libcudacxx's
                    and then Neighbour (First - 1, -1) in '(' | ','                                                        -- '_LIBCUDACXX_CONCAT (__, ...)',
                    and then Neighbour (Last  + 1, +1) in ',' | ')'                                                        -- which begins most of gcc's.
                    and then not Parameters.contains (Definition (First .. Last))
                    and then not Macros    .contains (Definition (First .. Last))
                  then
                     add_Prefix (Definition (First .. Last), most_Pasted => most_Tabled);     -- As boost's 258 of BOOST_PP_NOT_EQUAL_CHECK_.
                  end if;

                  First := Last + 1;
               else
                  First := First + 1;
               end if;
            end loop;
         end;
      end add_Pasted;

   begin
      loop
         Count  := Natural (Result.Length);
         Result := with_Bodies (Result, Macros);

         declare
            So_Far : constant Name_Set := Result;
         begin
            for Each of So_Far
            loop
               if         not Done.contains (Each)     -- As boost's preprocessor pastes thousands.
                 and then Macros.contains (Each)
               then
                  Done.include (Each);
                  add_Pasted (Macros (Each));
               end if;
            end loop;
         end;

         exit when Natural (Result.Length) = Count;
      end loop;

      return Result;
   end with_Pasted;



   function declaring_Definition (Definition : in String;   Macros : in Definition_Map) return String
   is
      Kept : unbounded_String;     -- The keywords of a declaration which the body has.


      function closing (Text : in String;   From : in Positive) return Natural
      --
      -- Where the bracket at From in the Text is closed, else zero.
      --
      is
         Opening : constant Character := Text (From);
         Closing : constant Character := (if Opening = '(' then ')' else ']');
         Depth   :          Natural   := 0;
         Each    :          Positive  := From;
      begin
         while Each <= Text'Last
         loop
            if Text (Each) in '"' | '''
            then
               Each := literal_End (Text, From => Each);

            elsif Text (Each) = Opening
            then
               Depth := Depth + 1;

            elsif Text (Each) = Closing
            then
               Depth := Depth - 1;

               if Depth = 0
               then
                  return Each;
               end if;
            end if;

            Each := Each + 1;
         end loop;

         return 0;
      end closing;


      function is_of_Layout (Text : in String) return Boolean
      --
      -- Whether the Text, of an attribute, is of the layout of a structure.
      --
      is (for some Each of Names_of (Text) => Each in "packed" | "__packed__" | "aligned"     | "__aligned__"
                                                     | "mode"   | "__mode__"   | "vector_size" | "__vector_size__");


      function is_Read (Text : in String) return Boolean
      --
      -- Whether the Text, of an attribute of the layout of a structure, is one which swig4ada
      -- reads, as 'packed' and 'aligned', not 'mode' nor 'vector_size'.
      --
      is (for all Each of Names_of (Text) => Each not in "mode" | "__mode__" | "vector_size" | "__vector_size__");


      function reduced (Text : in String;   Depth  : in Natural;
                                            Within : in Boolean) return Boolean
      --
      -- Whether the Text, of the body of a macro, is but what swig4ada may do without, the
      -- keywords of a declaration and the attributes of a layout which it reads, which are
      -- added to Kept. The Depth counts the macros which have been expanded to it, as a body may
      -- name its own macro, and it is Within one of parameters where any of them has some,
      -- whose arguments are not put in its body, so such an attribute is not kept there.
      --
      is
         Cursor : Positive := Text'First;


         function next_Opening return Natural
         --
         -- Where the next piece, after blanks, is a '(', else zero.
         --
         is
            Each : Positive := Cursor;
         begin
            while Each <= Text'Last and then Text (Each) in ' ' | HT | CR | LF
            loop
               Each := Each + 1;
            end loop;

            return (if Each <= Text'Last and then Text (Each) = '(' then Each else 0);
         end next_Opening;

      begin
         while Cursor <= Text'Last
         loop
            if Text (Cursor) in ' ' | HT | CR | LF
            then
               Cursor := Cursor + 1;

            elsif is_Word (Text (Cursor))
            then
               declare
                  Last : Positive := Cursor;
               begin
                  while Last < Text'Last and then is_Word (Text (Last + 1))
                  loop
                     Last := Last + 1;
                  end loop;

                  declare
                     Word    : constant String := Text (Cursor .. Last);
                     Opening :          Natural;
                  begin
                     Cursor  := Last + 1;
                     Opening := next_Opening;

                     if Word in "__attribute__" | "__attribute" | "__declspec" | "_Pragma" | "__pragma"
                     then
                        if        Opening = 0
                          or else closing (Text, Opening) = 0
                        then
                           return False;

                        elsif is_of_Layout (Text (Opening .. closing (Text, Opening)))     -- Which swig4ada reads, as a structure would be laid out otherwise.
                        then
                           if        Word not in "__attribute__" | "__attribute"
                             or else Within
                             or else not is_Read (Text (Opening .. closing (Text, Opening)))
                           then
                              return False;
                           end if;

                           append (Kept, " " & Word & " " & Text (Opening .. closing (Text, Opening)));
                        end if;

                        Cursor := closing (Text, Opening) + 1;

                     elsif Word = "__extension__"     -- As GLib's 'G_GNUC_EXTENSION', which but quiets gcc's warnings of what is GNU C.
                     then
                        null;

                     elsif Word in "_Static_assert" | "static_assert"     -- A check of the compiler's, as GLib's 'G_STATIC_ASSERT (e)'.
                     then
                        if Opening = 0 or else closing (Text, Opening) = 0
                        then
                           return False;
                        end if;

                        Cursor := closing (Text, Opening) + 1;

                     elsif Word in "extern" | "static" | "inline" | "__inline" | "__inline__" | "constexpr"     -- As libcudacxx's '_CCCL_GLOBAL_CONSTANT'.
                     then
                        append (Kept, " " & (if Word in "__inline" | "__inline__" then "inline" else Word));     -- Which swig4ada does not know.

                     elsif Word = "namespace"     -- As libcudacxx's '_LIBCUDACXX_BEGIN_NAMESPACE_STD', 'namespace cuda { namespace std {'.
                     then
                        declare
                           Name_First : Positive := Cursor;
                           Name_Last  : Natural;
                        begin
                           while Name_First <= Text'Last and then Text (Name_First) in ' ' | HT | CR | LF
                           loop
                              Name_First := Name_First + 1;
                           end loop;

                           Name_Last := Name_First - 1;

                           while         Name_Last < Text'Last     -- Its name, which may be a macro ('_LIBCUDACXX_ABI_NAMESPACE'), or have scopes ('A::B').
                             and then (is_Word (Text (Name_Last + 1)) or else Text (Name_Last + 1) = ':')
                           loop
                              Name_Last := Name_Last + 1;
                           end loop;

                           Cursor := Name_Last + 1;

                           if        Name_Last < Name_First
                             or else not is_Word (Text (Name_First))
                           then
                              return False;
                           end if;

                           if next_Opening /= 0     -- Of a macro of parameters, as thrust's '_CCCL_PP_SPLICE_WITH (_, THRUST, ...)'.
                           then
                              if closing (Text, next_Opening) = 0
                              then
                                 return False;
                              end if;

                              Name_Last := closing (Text, next_Opening);
                              Cursor    := Name_Last + 1;
                           end if;

                           while Cursor <= Text'Last and then Text (Cursor) in ' ' | HT | CR | LF
                           loop
                              Cursor := Cursor + 1;
                           end loop;

                           if Cursor > Text'Last or else Text (Cursor) /= '{'     -- Not 'namespace fs = std::filesystem;'.
                           then
                              return False;
                           end if;

                           append (Kept, " namespace " & Text (Name_First .. Name_Last));
                        end;

                     elsif Word in "public" | "protected" | "private"     -- As Qt's Q_SIGNALS, 'public', of a class's 'Q_SIGNALS:'.
                     then
                        append (Kept, " " & Word);

                        declare
                           After : Positive := Cursor;
                        begin
                           while After <= Text'Last and then Text (After) in ' ' | HT | CR | LF
                           loop
                              After := After + 1;
                           end loop;

                           if         After <= Text'Last
                             and then Text (After) = ':'
                             and then (After = Text'Last or else Text (After + 1) /= ':')
                           then
                              append (Kept, ":");
                              Cursor := After + 1;
                           end if;
                        end;

                     elsif Word in "virtual" | "override" | "final"     -- As protobuf's 'PROTOBUF_FINAL', after the ')' of a destructor.
                     then
                        append (Kept, " " & Word);

                     elsif Word in "noexcept" | "throw"     -- As 'noexcept (true)', 'throw ()'.
                     then
                        append (Kept, " " & Word);

                        if Opening /= 0
                        then
                           if        closing (Text, Opening) = 0
                             or else trim (Text (Opening + 1 .. closing (Text, Opening) - 1), Blanks, Blanks) not in "" | "true"
                           then
                              return False;
                           end if;

                           append (Kept, " " & Text (Opening .. closing (Text, Opening)));
                           Cursor := closing (Text, Opening) + 1;
                        end if;

                     elsif         Macros.contains (Word)
                       and then Depth < 10
                     then
                        declare
                           its_Definition : constant String  := Macros (Word);
                           has_Parameters : constant Boolean :=          its_Definition'Length > Word'Length
                                                                 and then its_Definition (its_Definition'First + Word'Length) = '(';
                        begin
                           if has_Parameters
                           then
                              if Opening = 0 or else closing (Text, Opening) = 0
                              then
                                 return False;     -- As it is not expanded then.
                              end if;

                              Cursor := closing (Text, Opening) + 1;
                           end if;

                           if not reduced (its_Definition (body_First (its_Definition) .. its_Definition'Last), Depth + 1,
                                           Within => Within or else has_Parameters)
                           then
                              return False;
                           end if;
                        end;

                     else
                        return False;
                     end if;
                  end;
               end;

            elsif         Text (Cursor) = '['     -- An attribute of C++, as '[[nodiscard]]'.
              and then Cursor < Text'Last
              and then Text (Cursor + 1) = '['
            then
               if        closing (Text, Cursor) = 0
                 or else is_of_Layout (Text (Cursor .. closing (Text, Cursor)))
               then
                  return False;
               end if;

               Cursor := closing (Text, Cursor) + 1;

            elsif Text (Cursor) = '"'     -- The "C" of 'extern "C"'.
            then
               if not (         Length (Kept) >= 6
                       and then Slice (Kept, Length (Kept) - 5, Length (Kept)) = "extern")
               then
                  return False;
               end if;

               append (Kept, " " & Text (Cursor .. literal_End (Text, From => Cursor)));
               Cursor := literal_End (Text, From => Cursor) + 1;

            elsif Text (Cursor) in '{' | '}'     -- Of 'extern "C" {' or a namespace, and its end.
            then
               append (Kept, " " & Text (Cursor));
               Cursor := Cursor + 1;

            else
               return False;
            end if;
         end loop;

         return True;
      end reduced;


      First : constant Positive := body_First (Definition);

   begin
      if not reduced (Definition (First .. Definition'Last), Depth => 0, Within => False)
      then
         return "";
      end if;

      return trim (Definition (Definition'First .. First - 1), Blanks, Blanks) & to_String (Kept);
   end declaring_Definition;



   function clearing_Macros (Text       : in String;
                             is_CPP     : in Boolean;
                             Ahead      : in Known_Macros;
                             Macros     : in Definition_Map;
                             Candidates : in Name_Set;
                             Given      : in Name_Set;
                             At_Line    : in Natural := 0) return Name_Set
   is
      Result : Name_Set := Candidates.difference (Given);


      function Errors (Names : in Name_Set) return Natural
      --
      -- Those which swig4ada sees with the Names and the Given defined ahead of the Text.
      --
      is
         Definitions : unbounded_String;
         Count       : Natural := 0;     -- Of their lines.
      begin
         for Each of with_Bodies (Names.union (Given), Macros)
         loop
            append (Definitions, "#define " & Macros (Each) & LF);
            Count := Count + 1;
         end loop;

         if At_Line = 0
         then
            return seen_Errors (to_String (Definitions) & Text, is_CPP, Ahead);
         end if;

         declare
            Parts : constant Unseen_Lines := unseen_Parts (to_String (Definitions) & Text, is_CPP, Ahead);
         begin
            return (if At_Line + Count in Parts'Range and then Parts (At_Line + Count).Part /= 0 then 0 else 1);
         end;
      end Errors;


      Seen   : constant Natural  := Errors (Name_Sets.empty_Set);
      Least  : constant Natural  := (if Seen = 0 or else Result.is_Empty then Seen else Errors (Result));     -- As most see none.
      All_of : constant Name_Set := Result;
   begin
      if Least = Seen
      then
         return Name_Sets.empty_Set;
      end if;

      for Each of All_of     -- Each which is not needed is taken out.
      loop
         if Errors (Result.difference (Name_Sets.to_Set (Each))) <= Least
         then
            Result.exclude (Each);
         end if;
      end loop;

      return Result;
   end clearing_Macros;




   function directive_Names (Text : in String;   Directive : in String) return Name_Set
   --
   -- The macros which each '#' or '%' line of the Text of the Directive ('define', 'undef') names.
   --
   is
      Result : Name_Set;
      First  : Positive := Text'First;
      Last   : Natural;
   begin
      while First <= Text'Last
      loop
         Last := Index (Text, [1 => LF], From => First);
         Last := (if Last = 0 then Text'Last else Last - 1);

         declare
            Line  : constant String  := Text (First .. Last);
            Start : constant Natural := Index (Line, Blanks, Test => ada.Strings.Outside);
         begin
            if         Start /= 0
              and then Line (Start) in '#' | '%'
            then
               declare
                  Rest  : constant String := trim (Line (Start + 1 .. Line'Last), Blanks, ada.Strings.maps.Null_Set);
                  First : constant String := first_Word (Rest);
               begin
                  if First = Directive
                  then
                     declare
                        Name : constant String := first_Word (trim (Rest (Rest'First + Directive'Length .. Rest'Last), Blanks, ada.Strings.maps.Null_Set));
                     begin
                        if Name /= ""
                        then
                           Result.include (Name);
                        end if;
                     end;
                  end if;
               end;
            end if;
         end;

         First := Last + 2;
      end loop;

      return Result;
   end directive_Names;



   function defined_Names (Text : in String) return Name_Set
   is (directive_Names (Text, "define"));



   function undefined_Names (Text : in String) return Name_Set
   is (directive_Names (Text, "undef"));



   function is_Own (Name : in String) return Boolean
   is (Name in "SWIG" | "SWIGADA" | "SWIGAda" | "SWIG_VERSION" | "SWIGWORDSIZE64" | "__STDC__");


end swig4ada_GUI.Header;
