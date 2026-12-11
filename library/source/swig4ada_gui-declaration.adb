with
     swig4ada_GUI.Header,

     ada.Characters.latin_1,
     ada.Strings.fixed;


package body swig4ada_GUI.Declaration
is
   use
        ada.Characters.latin_1,
        ada.Strings.unbounded;


   ----------
   --- Tokens
   --

   type Token is
      record
         First : Positive;     -- Within the code.
         Last  : Positive;
         Line  : Positive;
      end record;

   package Token_Vectors is new ada.Containers.Vectors (Positive, Token);
   subtype Token_Vector  is     Token_Vectors.Vector;


   function to_Tokens (Code : in String) return Token_Vector
   --
   -- A token is a word, a literal, a '::' or any other single character. The directives of
   -- the preprocessor are passed over.
   --
   is
      Result        : Token_Vector;
      Line          : Positive := 1;
      Cursor        : Positive := Code'First;
      Last          : Positive;
      is_Line_start : Boolean  := True;
   begin
      while Cursor <= Code'Last
      loop
         Last := Cursor;

         case Code (Cursor)
         is
            when LF =>
               Line          := Line + 1;
               is_Line_start := True;

            when ' ' | HT | CR =>
               null;

            when '#' =>
               if is_Line_start
               then
                  while         Last < Code'Last
                       and then Code (Last + 1) /= LF
                  loop
                     Last := Last + 1;
                  end loop;
               end if;

            when others =>
               is_Line_start := False;

               if Header.is_Word (Code (Cursor))
               then
                  while         Last < Code'Last
                       and then Header.is_Word (Code (Last + 1))
                  loop
                     Last := Last + 1;
                  end loop;

               elsif Code (Cursor) in '"' | '''
               then
                  Last := Header.literal_End (Code, From => Cursor);

               elsif         Cursor < Code'Last
                    and then Code (Cursor .. Cursor + 1) = "::"
               then
                  Last := Cursor + 1;
               end if;

               Result.append (Token' (Cursor, Last, Line));
               Line := Line + ada.Strings.fixed.Count (Code (Cursor .. Last), [1 => LF]);     -- Those within a literal.
         end case;

         Cursor := Last + 1;
      end loop;

      return Result;
   end to_Tokens;



   --------------
   --- Statements
   --

   type Statement is
      record
         First    : Positive;              -- Tokens.
         Last     : Positive;              -- The ';' or '{' which ends it.
         Scope    : unbounded_String;      -- Such as 'foo::Bar::', of the namespaces and classes which it is in.
         in_Class : Boolean;
      end record;

   package Statement_Vectors is new ada.Containers.Vectors (Positive, Statement);
   subtype Statement_Vector  is     Statement_Vectors.Vector;


   type Source (Length : Natural) is
      record
         Code           : String (1 .. Length);
         the_Tokens     : Token_Vector;
         the_Statements : Statement_Vector;
      end record;


   function Image (Self : in Source;   Each : in Positive) return String
   is
      the_Token : Token renames Self.the_Tokens (Each);
   begin
      return Self.Code (the_Token.First .. the_Token.Last);
   end Image;



   function is_Identifier (Self : in Source;   Each : in Positive) return Boolean
   is
      the_Token :          Token     renames Self.the_Tokens (Each);
      First     : constant Character :=      Self.Code (the_Token.First);
   begin
      return         Header.is_Word (First)
            and then First not in '0' .. '9';
   end is_Identifier;



   function Find (Self : in Source;   Word : in String;
                                      From : in Positive;
                                      To   : in Natural) return Natural
   --
   -- The first token from 'From' to 'To' which is the Word, or 0 when there is none.
   --
   is
   begin
      for Each in From .. To
      loop
         if Image (Self, Each) = Word
         then
            return Each;
         end if;
      end loop;

      return 0;
   end Find;



   function partner_of (Self : in Source;   Each : in Positive) return Positive
   --
   -- The token which closes the bracket at 'Each', or the last one when nothing does.
   --
   is
      Opener : constant String := Image (Self, Each);
      Closer : constant String := (if    Opener = "(" then ")"
                                   elsif Opener = "[" then "]"
                                   else                    "}");
      Depth  : Natural := 0;
   begin
      for Other in Each .. Self.the_Tokens.last_Index
      loop
         if Image (Self, Other) = Opener
         then
            Depth := Depth + 1;

         elsif Image (Self, Other) = Closer
         then
            Depth := Depth - 1;

            if Depth = 0
            then
               return Other;
            end if;
         end if;
      end loop;

      return Self.the_Tokens.last_Index;
   end partner_of;



   function class_Key (Self : in Source;   First, Last : in Positive) return Natural
   --
   -- The 'struct', or the like, of a definition whose '{' is at 'Last'. It is 0 when the '{' is
   -- of something else.
   --
   is
   begin
      for Each in First .. Last - 1
      loop
         declare
            Word : constant String := Image (Self, Each);
         begin
            if Word in "enum" | "=" | "("
            then
               return 0;

            elsif Word = "<"     -- The parameters of a template, which may have a 'class'.
            then
               return (if Image (Self, First) = "template" then 0 else Each);

            elsif Word in "struct" | "class" | "union"
            then
               return Each;
            end if;
         end;
      end loop;

      return 0;
   end class_Key;



   function class_Name (Self : in Source;   Key, Last : in Positive) return Natural
   --
   -- The token which is the name of a structure, or the like, or 0 when it has none. There may
   -- be macros between the Key and the name, and a 'final' or a base class after it.
   --
   is
      Result : Natural := 0;
   begin
      for Each in Key + 1 .. Last - 1
      loop
         exit when        Image (Self, Each) = ":"
                  or else Image (Self, Each) = "final";

         if is_Identifier (Self, Each)
         then
            Result := Each;
         end if;
      end loop;

      return Result;
   end class_Name;



   function to_Source (Text : in String) return Source
   is
      Code   : constant String := Header.without_Comments (Text);
      Result :          Source := (Length         => Code'Length,
                                   Code           => Code,
                                   the_Tokens     => <>,
                                   the_Statements => <>);

      type Scope is
         record
            Prefix   : unbounded_String;
            in_Class : Boolean := False;
         end record;

      package Scope_Vectors is new ada.Containers.Vectors (Positive, Scope);

      the_Scopes : Scope_Vectors.Vector;
      Current    : Scope;

      First      : Positive := 1;     -- The first token of the statement.
      Cursor     : Positive := 1;


      procedure add_Statement
      is
      begin
         if Cursor > First
         then
            Result.the_Statements.append (Statement' (First, Cursor, Current.Prefix, Current.in_Class));
         end if;
      end add_Statement;


      procedure enter (Name : in String;   is_Class : in Boolean)
      is
      begin
         the_Scopes.append (Current);

         Current := (Prefix   => Current.Prefix & Name & (if Name = "" then "" else "::"),
                     in_Class => Current.in_Class or else is_Class);
         First   := Cursor + 1;
      end enter;


      procedure read_Opening
      --
      -- The cursor is at a '{'.
      --
      is
         Space : constant Natural := Find      (Result, "namespace", First, Cursor - 1);
         Key   : constant Natural := class_Key (Result, First, Cursor);
      begin
         if         Cursor > First
           and then Image (Result, Cursor - 1) = """C"""     -- As in: extern "C" {
         then
            enter ("", is_Class => False);

         elsif Space /= 0
         then
            declare
               Name : unbounded_String;
            begin
               for Each in Space + 1 .. Cursor - 1
               loop
                  append (Name, Image (Result, Each));
               end loop;

               enter (to_String (Name), is_Class => False);
            end;

         elsif Find (Result, "typedef", First, Cursor - 1) /= 0
         then
            Cursor := partner_of (Result, Cursor);     -- The statement goes on to its ';'.

         elsif Key /= 0
         then
            add_Statement;

            declare
               Name : constant Natural := class_Name (Result, Key, Cursor);
            begin
               enter (Name     => (if Name = 0 then "" else Image (Result, Name)),
                      is_Class => True);
            end;

         elsif         Find (Result, "(",    First, Cursor - 1) /= 0
              and then Find (Result, "enum", First, Cursor - 1)  = 0
         then
            add_Statement;                             -- A function, which ends with its body.

            Cursor := partner_of (Result, Cursor);
            First  := Cursor + 1;

         else
            Cursor := partner_of (Result, Cursor);     -- An enumeration, or the value of a variable.
         end if;
      end read_Opening;

   begin
      Result.the_Tokens := to_Tokens (Code);

      while Cursor <= Result.the_Tokens.last_Index
      loop
         declare
            Word : constant String := Image (Result, Cursor);
         begin
            if Word = "("
            then
               Cursor := partner_of (Result, Cursor);

            elsif Word = "{"
            then
               read_Opening;

            elsif Word = "}"
            then
               if not the_Scopes.is_Empty
               then
                  Current := the_Scopes.last_Element;
                  the_Scopes.delete_last;
               end if;

               First := Cursor + 1;

            elsif Word = ";"
            then
               add_Statement;
               First := Cursor + 1;

            elsif         Word = ":"
                 and then Cursor = First + 1
                 and then Image (Result, First) in "public" | "protected" | "private"
            then
               First := Cursor + 1;
            end if;
         end;

         Cursor := Cursor + 1;
      end loop;

      return Result;
   end to_Source;



   function Slice (Self : in Source;   First, Last : in Positive) return String
   --
   -- The code of the tokens, on one line and with single spaces, but for none within a bracket.
   --
   is
      Result   : unbounded_String;
      is_Blank : Boolean   := False;
      Prior    : Character := ' ';
   begin
      for Each of Self.Code (Self.the_Tokens (First).First .. Self.the_Tokens (Last).Last)
      loop
         if Each in ' ' | HT | CR | LF
         then
            is_Blank := True;
         else
            append (Result, (if         is_Blank
                               and then Prior /= '('
                               and then Each  /= ')' then " " else "") & Each);
            is_Blank := False;
            Prior    := Each;
         end if;
      end loop;

      return to_String (Result);
   end Slice;



   ---------
   --- Types
   --

   function Types (Text : in String) return Vector
   is
      Self      : constant Source := to_Source (Text);
      the_Types :          Vector;
      Found     :          Header.Name_Set;     -- The texts of the types so far.


      procedure add (the_Statement : in Statement;   Name        : in String;
                                                     Declaration : in String)
      is
         Scope   : unbounded_String := the_Statement.Scope;
         Opening : unbounded_String;
         Closing : unbounded_String;
         Result  : Item;
      begin
         while Scope /= ""
         loop
            declare
               Colons : constant Positive := Index (Scope, "::");
            begin
               append (Opening, "namespace " & Slice (Scope, 1, Colons - 1) & " { ");
               append (Closing, " }");
               Delete (Scope, 1, Colons + 1);
            end;
         end loop;

         Result := (Name => the_Statement.Scope & Name,
                    Text => Opening & Declaration & Closing);

         if not Found.contains (to_String (Result.Text))
         then
            Found    .include (to_String (Result.Text));
            the_Types.append  (Result);
         end if;
      end add;


      procedure read_Typedef (the_Statement : in Statement;   First : in Positive)
      --
      -- The 'typedef' is at First.
      --
      is
         Last  : constant Positive := the_Statement.Last;
         Brace : constant Natural  := Find (Self, "{", First, Last);
         Each  :          Positive := First + 1;
      begin
         if         Brace /= 0
           and then Find (Self, "enum", First, Brace) /= 0
         then
            return;
         end if;

         while Each < Last
         loop
            declare
               Word : constant String := Image (Self, Each);
               Next : constant String := Image (Self, Each + 1);
            begin
               if Word in "{" | "["
               then
                  Each := partner_of (Self, Each);

               elsif Word = "("
               then
                  declare
                     Closing : constant Positive := partner_of (Self, Each);
                  begin
                     if         Closing < Last     -- As in: typedef int (*Name) (void);
                       and then Image         (Self, Closing + 1) = "("
                       and then is_Identifier (Self, Closing - 1)
                       and then Brace = 0
                     then
                        add (the_Statement, Name        => Image (Self, Closing - 1),
                                            Declaration => Slice (Self, First, Last));
                        return;
                     end if;

                     Each := Closing;
                  end;

               elsif         is_Identifier (Self, Each)
                    and then Next in ";" | "," | "["
               then
                  if Brace = 0
                  then
                     add (the_Statement, Name        => Word,
                                         Declaration => Slice (Self, First, Last));

                  elsif         Image (Self, Each - 1) /= "*"
                       and then Next                   /= "["
                  then
                     add (the_Statement, Name        => Word,
                                         Declaration => "struct " & Word & ';');
                  end if;
               end if;
            end;

            Each := Each + 1;
         end loop;
      end read_Typedef;

   begin
      for Each of Self.the_Statements
      loop
         if not Each.in_Class
         then
            declare
               the_Typedef : constant Natural := Find      (Self, "typedef", Each.First, Each.Last);
               Key         : constant Natural := class_Key (Self, Each.First, Each.Last);
               Name        : constant Natural := (if Key = 0 then 0 else class_Name (Self, Key, Each.Last));
            begin
               if the_Typedef /= 0
               then
                  read_Typedef (Each, First => the_Typedef);

               elsif         Image (Self, Each.First) = "using"
                    and then Find  (Self, "=", Each.First, Each.Last) = Each.First + 2
               then
                  add (Each, Name        => Image (Self, Each.First + 1),
                             Declaration => Slice (Self, Each.First, Each.Last));

               elsif         Name /= 0
                    and then (        Image (Self, Each.Last) = "{"
                              or else (Name = Each.Last - 1 and then Name = Key + 1))     -- As 'struct Foo;', and not 'struct Foo bar;'.
               then
                  add (Each, Name        => Image (Self, Name),
                             Declaration => Image (Self, Key) & ' ' & Image (Self, Name) & ';');
               end if;
            end;
         end if;
      end loop;

      return the_Types;
   end Types;



   -----------
   --- Subject
   --

   function Subject (Text : in String;   Name : in String;
                                         Line : in Positive;
                                         is_CPP : in Boolean) return String
   is
      Self     : constant Source           := to_Source (Text);
      Result   :          unbounded_String;
      Distance :          Natural          := Natural'Last;


      procedure consider (the_Statement : in Statement;   Each : in Positive)
      --
      -- The name is at 'Each'.
      --
      is
         is_Function : constant Boolean := Image (Self, Each + 1) = "(";
         Last        : constant Positive := (if is_Function then partner_of (Self, Each + 1) else Each);

         first_Line  : constant Positive := Self.the_Tokens (Each).Line;
         last_Line   : constant Positive := Self.the_Tokens (Last).Line;

         Away        : constant Natural  := (if    Line < first_Line then first_Line - Line
                                             elsif Line > last_Line  then Line - last_Line
                                             else                         0);
      begin
         if Away < Distance
         then
            Distance := Away;

            if is_CPP
            then
               Result := (if the_Statement.Scope = "" then to_unbounded_String ("::") else the_Statement.Scope);
               append (Result, Name);

               if is_Function
               then
                  append (Result, ' ' & Slice (Self, Each + 1, Last));

                  if         Last < the_Statement.Last
                    and then Image (Self, Last + 1) = "const"
                  then
                     append (Result, " const");
                  end if;
               end if;
            else
               Result := to_unbounded_String (Name);
            end if;
         end if;
      end consider;

   begin
      for the_Statement of Self.the_Statements
      loop
         declare
            Each : Positive := the_Statement.First;
         begin
            while Each < the_Statement.Last
            loop
               if Image (Self, Each) in "(" | "{"
               then
                  Each := partner_of (Self, Each);

               elsif         Image (Self, Each) = Name
                    and then Image (Self, Each + 1) in "(" | ";" | "=" | "[" | ","
               then
                  consider (the_Statement, Each);
               end if;

               Each := Each + 1;
            end loop;
         end;
      end loop;

      if         Result = ""
        and then not is_CPP
        and then Find (Self, Name, From => 1, To => Self.the_Tokens.last_Index) /= 0
      then
         return Name;
      end if;

      return to_String (Result);
   end Subject;


end swig4ada_GUI.Declaration;
