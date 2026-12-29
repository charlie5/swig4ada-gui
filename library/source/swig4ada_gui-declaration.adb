with
     ada.Characters.latin_1,
     ada.Containers.indefinite_ordered_Maps,
     ada.Containers.ordered_Maps,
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
         First      : Positive;              -- Tokens.
         Last       : Positive;              -- The ';' or '{' which ends it.
         Scope      : unbounded_String;      -- Such as 'foo::Bar::', of the namespaces and classes which it is in.
         in_Class   : Boolean;
         is_Private : Boolean;
         is_Hidden  : Boolean;             -- A macro, which may begin a namespace, comes before it.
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
            Prefix     : unbounded_String;
            in_Class   : Boolean := False;
            is_Private : Boolean := False;
         end record;

      package Scope_Vectors is new ada.Containers.Vectors (Positive, Scope);

      the_Scopes : Scope_Vectors.Vector;
      Current    : Scope;

      First      : Positive := 1;     -- The first token of the statement.
      Cursor     : Positive := 1;
      is_Hidden  : Boolean  := False;


      procedure pass_Macros
      --
      -- Those which are ahead of the statement, as one which begins a namespace may be.
      --
      is
         function is_Macro (Word : in String) return Boolean
         is (        Word (Word'First) in 'A' .. 'Z'
             and then (for all Each of Word => Each in 'A' .. 'Z' | '0' .. '9' | '_'));

      begin
         while         First + 1 < Cursor
              and then is_Macro (Image (Result, First))
              and then Image (Result, First + 1) in "template" | "typedef" | "using" | "struct" | "class" | "union" | "enum" | "namespace"
         loop
            is_Hidden := is_Hidden or else ada.Strings.fixed.Index (Image (Result, First), "NAMESPACE") /= 0;
            First     := First + 1;
         end loop;
      end pass_Macros;


      procedure add_Statement
      is
      begin
         pass_Macros;

         if Cursor > First
         then
            Result.the_Statements.append (Statement' (First, Cursor, Current.Prefix, Current.in_Class, Current.is_Private, is_Hidden));
         end if;
      end add_Statement;


      procedure enter (Name : in String;   is_Class   : in Boolean;
                                           is_Private : in Boolean := False)
      is
      begin
         the_Scopes.append (Current);

         Current := (Prefix     => Current.Prefix & Name & (if Name = "" then "" else "::"),
                     in_Class   => Current.in_Class or else is_Class,
                     is_Private => is_Private);
         First   := Cursor + 1;
      end enter;


      procedure read_Opening
      --
      -- The cursor is at a '{'.
      --
      is
         Space : Natural;
         Key   : Natural;
      begin
         pass_Macros;

         Space := Find      (Result, "namespace", First, Cursor - 1);
         Key   := class_Key (Result, First, Cursor);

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
               enter (Name       => (if Name = 0 then "" else Image (Result, Name)),
                      is_Class   => True,
                      is_Private => Image (Result, Key) = "class");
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
               Current.is_Private := Image (Result, First) = "private";
               First              := Cursor + 1;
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

   function Use_of (Self : in Source;   the_Statement : in Statement) return Type_Use;     -- See 'Uses', below.


   function Subject (Text : in String;   Name : in String;
                                         Line : in Positive;
                                         is_CPP : in Boolean) return String
   is
      Self     : constant Source           := to_Source (Text);
      Result   :          unbounded_String;
      Distance :          Natural          := Natural'Last;


      function Start return Positive
      --
      -- Where the declaration which the Line is of begins, where it declares the Name, else the
      -- Line. Only the declarations which begin there are read for their names.
      --
      is
         Begun : Natural := 0;
      begin
         for Each of Self.the_Statements
         loop
            if Self.the_Tokens (Each.First).Line in Begun + 1 .. Line
            then
               Begun := Self.the_Tokens (Each.First).Line;
            end if;
         end loop;

         for Each of Self.the_Statements
         loop
            if         Self.the_Tokens (Each.First).Line = Begun
              and then Use_of (Self, Each).Names.contains (Name)
            then
               return Begun;
            end if;
         end loop;

         return Line;
      end Start;


      From : constant Positive := Start;


      procedure consider (the_Statement : in Statement;   Each : in Positive)
      --
      -- The name is at 'Each'.
      --
      is
         is_Function : constant Boolean := Image (Self, Each + 1) = "(";
         Last        : constant Positive := (if is_Function then partner_of (Self, Each + 1) else Each);

         first_Line  : constant Positive := Self.the_Tokens (Each).Line;
         last_Line   : constant Positive := Self.the_Tokens (Last).Line;

         Away        : constant Natural  := (if    From < first_Line then first_Line - From
                                             elsif From > last_Line  then From - last_Line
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


   ---------
   --- Names
   --

   function closing_Angle (Self : in Source;   Each, Last : in Positive) return Natural
   --
   -- The '>' which closes the '<' at 'Each', or 0 when it is not that of a template.
   --
   is
      Cursor : Positive := Each;
      Depth  : Natural  := 0;
   begin
      while Cursor <= Last
      loop
         declare
            Word : constant String := Image (Self, Cursor);
         begin
            if Word = "("
            then
               Cursor := partner_of (Self, Cursor);

            elsif Word in "{" | "}" | ";"
            then
               return 0;

            elsif Word = "<"
            then
               Depth := Depth + 1;

            elsif Word = ">"
            then
               Depth := Depth - 1;

               if Depth = 0
               then
                  return Cursor;
               end if;
            end if;
         end;

         Cursor := Cursor + 1;
      end loop;

      return 0;
   end closing_Angle;



   procedure read_Copying (Self : in Source;   Names : in out Name_Vector)
   --
   -- Finds the classes whose objects can not be copied, or not unless the parts of them can be.
   --
   is
      type Copying is
         record
            has_Copy   : Boolean := False;     -- The constructor,
            has_Assign : Boolean := False;     -- and the operator.
            has_Move   : Boolean := False;     -- Either, which leaves the class without those of a copy which it does not declare.
            is_Barred  : Boolean := False;     -- One of a copy is deleted, or is private.
            is_Fixed   : Boolean := False;     -- A member is a constant or a reference, so has the same value always.
            Parts      : Filenames.Vector;
         end record;

      package Index_Maps   is new ada.Containers.indefinite_ordered_Maps (String, Positive);
      package Copying_Maps is new ada.Containers.ordered_Maps            (Positive, Copying);

      the_Classes : Index_Maps.Map;       -- Where each is in the Names.
      the_Copying : Copying_Maps.Map;


      procedure read_Bases (the_Statement : in Statement)
      --
      -- Of the definition of a class.
      --
      is
         Name   : constant Natural  := class_Name (Self, Key => the_Statement.First, Last => the_Statement.Last);
         Class  : constant String   := (if Name = 0 then "" else to_String (the_Statement.Scope) & Image (Self, Name));
         Colon  : constant Natural  := Find (Self, ":", the_Statement.First, the_Statement.Last);
         First  :          Positive := Colon + 1;
         Cursor :          Positive := Colon + 1;
      begin
         if        Colon = 0
           or else not the_Classes.contains (Class)
         then
            return;
         end if;

         while Cursor <= the_Statement.Last
         loop
            if Image (Self, Cursor) in "public" | "protected" | "private" | "virtual"
            then
               First := Cursor + 1;

            elsif Image (Self, Cursor) = "<"
            then
               Cursor := Natural'Max (Cursor, closing_Angle (Self, Cursor, the_Statement.Last - 1));

            elsif Image (Self, Cursor) in "," | "{"
            then
               if Cursor > First
               then
                  Filenames.add (Slice (Self, First, Cursor - 1), To => the_Copying (the_Classes (Class)).Parts);
               end if;

               First := Cursor + 1;
            end if;

            Cursor := Cursor + 1;
         end loop;
      end read_Bases;


      procedure read_Member (the_Statement : in     Statement;
                             Class         : in     String;     -- With no namespace.
                             Copying       : in out read_Copying.Copying)
      is
         Cursor : Positive := the_Statement.First;
         Name   : Natural  := 0;


         procedure read_Parameters (Opener : in Positive;   is_Constructor : in Boolean)
         is
            Closer    : constant Positive := partner_of (Self, Opener);
            Reference : constant Natural  := Find (Self, "&", Opener, Closer);
         begin
            if         Reference /= 0
              and then Find (Self, Class, Opener, Closer) /= 0
              and then Find (Self, ",",   Opener, Closer)  = 0
            then
               if Image (Self, Reference + 1) = "&"
               then
                  Copying.has_Move := True;

               else
                  Copying.has_Copy   := Copying.has_Copy   or else     is_Constructor;
                  Copying.has_Assign := Copying.has_Assign or else not is_Constructor;
                  Copying.is_Barred  :=         Copying.is_Barred
                                        or else the_Statement.is_Private
                                        or else Find (Self, "delete", Closer, the_Statement.Last) /= 0;
               end if;
            end if;
         end read_Parameters;

      begin
         while Cursor < the_Statement.Last
         loop
            declare
               Word : constant String := Image (Self, Cursor);
            begin
               if Word in "friend" | "static" | "typedef" | "using" | "enum" | "struct" | "class" | "union" | "template"
               then
                  return;

               elsif Word = "("
               then
                  if         Image (Self, Cursor - 1) = "="
                    and then Cursor > the_Statement.First + 1
                    and then Image (Self, Cursor - 2) = "operator"
                  then
                     read_Parameters (Cursor, is_Constructor => False);

                  elsif         Cursor > the_Statement.First
                       and then Image (Self, Cursor - 1) = Class
                       and then Image (Self, Positive'Max (Cursor - 2, 1)) /= "~"
                  then
                     read_Parameters (Cursor, is_Constructor => True);
                  end if;

                  return;

               elsif Word = "<"
               then
                  Cursor := Natural'Max (Cursor, closing_Angle (Self, Cursor, the_Statement.Last));

               elsif         Word in "=" | "[" | ":" | "," | "{"
                    and then Image (Self, the_Statement.First) /= "operator"
                    and then (Cursor = the_Statement.First or else Image (Self, Cursor - 1) /= "operator")
               then
                  exit;

               elsif is_Identifier (Self, Cursor)
               then
                  Name := Cursor;
               end if;
            end;

            Cursor := Cursor + 1;
         end loop;

         if Name > the_Statement.First     -- It is a variable, as it has no parameters.
         then
            declare
               Mark : constant String := Image (Self, Name - 1);
            begin
               if        Mark = "&"
                 or else (Mark /= "*" and then Image (Self, the_Statement.First) = "const")
               then
                  Copying.is_Fixed := True;

               elsif Mark /= "*"
               then
                  Filenames.add (Slice (Self, the_Statement.First, Name - 1), To => Copying.Parts);
               end if;
            end;
         end if;
      end read_Member;

   begin
      for Each in 1 .. Names.last_Index
      loop
         if         Names (Each).is_Defined
           and then Names (Each).Alias = ""
         then
            the_Classes.include (to_String (Names (Each).Name), Each);
            the_Copying.include (Each, (others => <>));
         end if;
      end loop;

      for Each of Self.the_Statements
      loop
         declare
            Scope : constant String := to_String (Each.Scope);
            Class : constant String := (if Scope = "" then "" else Scope (Scope'First .. Scope'Last - 2));
         begin
            if         Image (Self, Each.First) in "struct" | "class"
              and then Image (Self, Each.Last)   = "{"
            then
               read_Bases (Each);

            elsif         Each.in_Class
                 and then the_Classes.contains (Class)
            then
               read_Member (Each,
                            Class   => Class (ada.Strings.fixed.Index (":" & Class, ":", Going => ada.Strings.Backward) + Class'First - 1 .. Class'Last),
                            Copying => the_Copying (the_Classes (Class)));
            end if;
         end;
      end loop;

      for Each in the_Copying.iterate
      loop
         declare
            Copying : read_Copying.Copying renames the_Copying (Each);
            Class   : Type_Name            renames Names (Copying_Maps.Key (Each));
         begin
            Class.is_Uncopyable :=         Copying.is_Barred
                                   or else (Copying.is_Fixed and then not Copying.has_Assign)
                                   or else (Copying.has_Move and then not (Copying.has_Copy and then Copying.has_Assign));

            if not (Copying.has_Copy and then Copying.has_Assign)
            then
               Class.Parts := Copying.Parts;
            end if;
         end;
      end loop;
   end read_Copying;



   function Names (Text : in String) return Name_Vector
   is
      Self   : constant Source := to_Source (Text);
      Result :          Name_Vector;


      procedure read (the_Statement : in Statement)
      is
         First       : Positive          := the_Statement.First;
         Last        : constant Positive := the_Statement.Last;
         is_Template : Boolean           := False;


         procedure add (Name : in Positive;   Alias      : in String  := "";
                                              is_Defined : in Boolean := True)
         is
         begin
            if is_Identifier (Self, Name)
            then
               Result.append (Type_Name' (Name        => the_Statement.Scope & Image (Self, Name),
                                          Scope       => the_Statement.Scope,
                                          Alias       => to_unbounded_String (Alias),
                                          is_in_Class => the_Statement.in_Class,
                                          is_Template => is_Template,
                                          is_Defined  => is_Defined,
                                          is_Hidden   => the_Statement.is_Hidden,
                                          others      => <>));
            end if;
         end add;


         procedure read_Typedef
         --
         -- Of a typedef which gives more than one name, the last is found alone, and with no alias.
         --
         is
            Cursor    : Positive := First + 1;
            is_Simple : Boolean  := True;
         begin
            while Cursor < Last - 1
            loop
               declare
                  Word : constant String := Image (Self, Cursor);
               begin
                  if Word = "<"
                  then
                     Cursor := Natural'Max (closing_Angle (Self, Cursor, Last), Cursor);

                  elsif Word in "(" | "[" | "{" | ","
                  then
                     is_Simple := False;
                     exit;
                  end if;
               end;

               Cursor := Cursor + 1;
            end loop;

            if Last > First + 2
            then
               add (Last - 1, Alias => (if is_Simple then Slice (Self, First + 1, Last - 2) else ""));
            end if;
         end read_Typedef;

      begin
         if Image (Self, First) = "template"
         then
            is_Template := True;
            First       := closing_Angle (Self, First + 1, Last) + 1;
         end if;

         if        (is_Template and then First = 1)     -- The brackets of the template do not match.
           or else First >= Last
         then
            null;

         elsif Image (Self, First) = "typedef"
         then
            read_Typedef;

         elsif         Image (Self, First) = "using"
              and then Image (Self, First + 2) = "="
         then
            add (First + 1, Alias => Slice (Self, First + 3, Last - 1));

         elsif Image (Self, First) = "enum"
         then
            declare
               Name : constant Positive := (if Image (Self, First + 1) in "class" | "struct" then First + 2 else First + 1);
            begin
               add (Name, is_Defined => Name < Last and then Image (Self, Name + 1) in "{" | ":");
            end;

         elsif Image (Self, First) in "struct" | "class" | "union"
         then
            declare
               Opening : constant Natural := Find       (Self, "{", First, Last);
               Name    : constant Natural := class_Name (Self, Key => First, Last => (if Opening = 0 then Last else Opening));
            begin
               if         Name /= 0
                 and then Image (Self, Name + 1) /= ">"                -- As in a specialisation of a template.
                 and then (Opening /= 0 or else Name = Last - 1)
               then
                  add (Name, is_Defined => Opening /= 0);
               end if;
            end;
         end if;
      end read;

   begin
      for Each of Self.the_Statements
      loop
         read (Each);
      end loop;

      read_Copying (Self, Result);

      return Result;
   end Names;



   --------
   --- Uses
   --

   function Use_of (Self : in Source;   the_Statement : in Statement) return Type_Use
   is
      Result : Type_Use := (Line          => Self.the_Tokens (the_Statement.First).Line,
                            Scope         => the_Statement.Scope,
                            is_Template   => Image (Self, the_Statement.First) = "template",
                            is_Definition => Image (Self, the_Statement.Last)  = "{",
                            others        => <>);
      Each        : Positive := the_Statement.First;
      Last        : Positive;
      Depth       : Natural  := 0;          -- Of the parentheses which the token is within, as of the parameters of a function.
      Braces      : Natural  := 0;          -- Of the braces, as of the body of a class template, which is read as one declaration.
      enum_Level  : Natural  := 0;          -- That of the braces of the literals of an enumeration, while the token is within them.
      enum_Seen   : Boolean  := False;      -- An 'enum' has come since the latest brace or ';', so the next '{' begins its literals.
      in_Bases    : Boolean  := False;      -- Those of a class, after its name and the ':', which it does not declare.
      in_Value    : Boolean  := False;      -- The token is within a value, from an '=' up to the ',' or ';' which ends it.
      value_Level : Natural  := 0;          -- That of the braces which the '=' is within.


      function is_class_Name (Name : in Positive) return Boolean
      --
      -- Whether the token, which a ':' or 'final' follows, is the name in the head of a class,
      -- after its key and any macros, as 'Bar' in 'class FOO_API Bar : public Base'.
      --
      is
      begin
         for Each in reverse the_Statement.First .. Name - 1
         loop
            if Image (Self, Each) in "class" | "struct" | "union"
            then
               return True;

            elsif not is_Identifier (Self, Each)
            then
               return False;
            end if;
         end loop;

         return False;
      end is_class_Name;

   begin
      while Each < the_Statement.Last
      loop
         Last := Each;

         if Image (Self, Each) = "("
         then
            Depth := Depth + 1;

         elsif         Image (Self, Each) = ")"
              and then Depth > 0
         then
            Depth := Depth - 1;

         elsif Depth = 0 and then Image (Self, Each) = "{"
         then
            Braces     := Braces + 1;
            enum_Level := (if enum_Seen then Braces else enum_Level);
            enum_Seen  := False;
            in_Bases   := False;

         elsif Depth = 0 and then Image (Self, Each) = "}"
         then
            enum_Level := (if Braces = enum_Level then 0 else enum_Level);
            Braces     := (if Braces = 0 then 0 else Braces - 1);
            in_Value   := in_Value and then Braces >= value_Level;
            enum_Seen  := False;

         elsif Depth = 0 and then Image (Self, Each) = ";"
         then
            in_Value  := False;
            enum_Seen := False;

         elsif         Depth = 0
              and then Image (Self, Each) = "="
              and then not in_Value
         then
            in_Value    := True;
            value_Level := Braces;

         elsif         Depth = 0
              and then Image (Self, Each) = ","
              and then in_Value
              and then Braces = value_Level
         then
            in_Value := False;

         elsif is_Identifier (Self, Each)
         then
            enum_Seen := enum_Seen or else Image (Self, Each) = "enum";

            if         Depth = 1                                         -- The name of a pointer to a function, as in 'typedef int (*f) (int);'.
              and then Each > the_Statement.First + 1
              and then Image (Self, Each - 1) = "*"
              and then Image (Self, Each - 2) = "("
              and then Image (Self, Each + 1) = ")"
              and then not in_Value
            then
               Result.Names.include (Image (Self, Each));

            elsif      Depth = 0     -- A parameter is not declared beyond the function,
              and then not in_Bases
              and then not in_Value  -- nor is what a value names,
              and then not (Each > the_Statement.First and then Image (Self, Each - 1) = "operator")     -- nor the type which an operator converts to,
              and then not (Image (Self, Each + 1) = "(" and then Image (Self, Each + 2) in "*" | "&")      -- nor that which a pointer to a function returns.
            then
               if        Image (Self, Each + 1) in "(" | ";" | "=" | "[" | "," | "{"
                 or else (Image (Self, Each + 1) = "}" and then enum_Level /= 0 and then Braces = enum_Level)     -- The last literal of an enumeration.
               then
                  Result.Names.include (Image (Self, Each));

               elsif         Image (Self, Each + 1) in ":" | "final"            -- The head of a class which has bases.
                     and then is_class_Name (Each)
               then
                  Result.Names.include (Image (Self, Each));
                  in_Bases := True;
               end if;
            end if;

            loop
               if         Image (Self, Last + 1) = "<"
                 and then closing_Angle (Self, Last + 1, the_Statement.Last) /= 0
               then
                  Last := closing_Angle (Self, Last + 1, the_Statement.Last);
               end if;

               exit when not (         Last + 2 < the_Statement.Last
                              and then Image         (Self, Last + 1) = "::"
                              and then is_Identifier (Self, Last + 2));
               Last := Last + 2;
            end loop;

            Filenames.add (Slice (Self, Each, Last), To => Result.Types);
         end if;

         Each := Last + 1;
      end loop;

      return Result;
   end Use_of;



   function Uses (Text : in String) return Use_Vector
   is
      Self   : constant Source := to_Source (Text);
      Result :          Use_Vector;
   begin
      for Each of Self.the_Statements
      loop
         Result.append (Use_of (Self, Each));
      end loop;

      return Result;
   end Uses;



   function is_Fundamental (Name : in String) return Boolean
   --
   -- Whether it is a keyword which names a fundamental type, which a template may be given.
   --
   is (Name in "bool"   | "char"     | "char8_t"  | "char16_t" | "char32_t" | "double" | "float"
             | "int"    | "long"     | "short"    | "signed"   | "unsigned" | "wchar_t");



   function is_Keyword (Name : in String) return Boolean
   is
   begin
      return        is_Fundamental (Name)
             or else Name in "alignas"      | "alignof"          | "asm"              | "auto"         | "break"
                           | "case"         | "catch"            | "class"            | "concept"      | "const"
                           | "consteval"    | "constexpr"        | "constinit"        | "const_cast"   | "continue"
                           | "co_await"     | "co_return"        | "co_yield"         | "decltype"     | "default"
                           | "delete"       | "do"               | "dynamic_cast"     | "else"         | "enum"
                           | "explicit"     | "export"           | "extern"           | "false"        | "final"
                           | "for"          | "friend"           | "goto"             | "if"           | "inline"
                           | "mutable"      | "namespace"        | "new"              | "noexcept"     | "nullptr"
                           | "operator"     | "override"         | "private"          | "protected"    | "public"
                           | "register"     | "reinterpret_cast" | "requires"         | "restrict"     | "return"
                           | "sizeof"       | "static"           | "static_assert"    | "static_cast"  | "struct"
                           | "switch"       | "template"         | "this"             | "thread_local" | "throw"
                           | "true"         | "try"              | "typedef"          | "typeid"       | "typename"
                           | "union"        | "using"            | "virtual"          | "void"         | "volatile"
                           | "while";
   end is_Keyword;



   function nearest (Line : in Positive;   the_Uses : in Use_Vector) return Natural
   --
   -- The index of the declaration which the Line is in, or of the last before it. Zero where
   -- the Line is ahead of every declaration.
   --
   is
      Result : Natural := 0;
   begin
      for Each in the_Uses.first_Index .. the_Uses.last_Index
      loop
         exit when the_Uses (Each).Line > Line;
         Result := Each;
      end loop;

      return Result;
   end nearest;



   function qualified (Name : in String;   Line     : in Positive;
                                            the_Uses : in Use_Vector) return String
   is
      Here : constant Natural := nearest (Line, the_Uses);
   begin
      if is_Keyword (Name) and then not is_Fundamental (Name)
      then
         return "";
      end if;

      if         Here /= 0
        and then the_Uses (Here).Names.contains (Name)
      then
         return to_String (the_Uses (Here).Scope) & Name;
      end if;

      return Name;
   end qualified;



   function chosen (Name : in String;   Line     : in Natural;
                                         Here     : in Natural;
                                         the_Uses : in Use_Vector) return Natural
   --
   -- The index of the best of the declarations of the Name, as seen from the Line, as declared_At
   -- chooses. The Line is zero for the global scope, from outside the header. The declaration
   -- Here, which the Line is in, is left out, unless it is zero.
   --
   is
      use
           ada.Strings,
           ada.Strings.fixed;

      Colons     : constant Natural := Index (Name, "::", Going => Backward);
      Last_Part  : constant String  := (if Colons = 0 then Name else Name (Colons + 2 .. Name'Last));
      here_Scope : constant String  := (if Here = 0 then "" else to_String (the_Uses (Here).Scope));


      type Rank is
         record
            is_Whole      : Boolean;     -- It has all the scopes which the Name has, rather than leaving out the outer of them,
            is_Visible    : Boolean;     -- it is within the scopes which the Line is in, as C++ would see it from there,
            Depth         : Natural;     -- and the innermost of those, which hides the others, is the deepest.
            is_Definition : Boolean;
            is_After      : Boolean;     -- It comes after the Line.
         end record;


      function "<" (Left, Right : in Rank) return Boolean
      --
      -- Whether the Left is the worse.
      --
      is (if    Left.is_Whole      /= Right.is_Whole      then Right.is_Whole
          elsif Left.is_Visible    /= Right.is_Visible    then Right.is_Visible
          elsif Left.Depth         /= Right.Depth         then Left.Depth < Right.Depth
          elsif Left.is_Definition /= Right.is_Definition then Right.is_Definition
          else                                                 Right.is_After and not Left.is_After);


      Best      : Natural := 0;
      best_Rank : Rank    := (is_Whole | is_Visible | is_Definition | is_After => False,     -- The worst, which is not read while Best is zero.
                              Depth                                            => 0);


      function ends_with (Text : in String;   Suffix : in String) return Boolean
      is (Text'Length >= Suffix'Length and then Text (Text'Last - Suffix'Length + 1 .. Text'Last) = Suffix);

   begin
      for Each in the_Uses.first_Index .. the_Uses.last_Index     -- In order, so that the first of those which rank alike is kept.
      loop
         if         Each /= Here
           and then the_Uses (Each).Names.contains (Last_Part)
         then
            declare
               Full     : constant String  := to_String (the_Uses (Each).Scope) & Last_Part;
               is_Whole : constant Boolean :=         Full = Name
                                              or else ends_with (Full, "::" & Name);          -- The Name leaves out scopes which the declaration is in.
               is_Part  : constant Boolean :=          ends_with (Name, "::" & Full)          -- The declaration leaves out scopes which the Name has,
                                              and then (   Index (Full, "::") /= 0            -- but for a class at least.
                                                        or Index (Name (Name'First .. Name'Last - Full'Length - 2), "::") = 0);
            begin
               if is_Whole or is_Part
               then
                  declare
                     Outer    : constant String  := (if is_Whole then Full (Full'First .. Full'Last - Name'Length)     -- The scopes which the Name leaves out.
                                                                 else "");
                     Visible  : constant Boolean :=          is_Whole
                                                    and then here_Scope'Length >= Outer'Length
                                                    and then here_Scope (here_Scope'First .. here_Scope'First + Outer'Length - 1) = Outer;
                     the_Rank : constant Rank    := (is_Whole      => is_Whole,
                                                     is_Visible    => Visible,
                                                     Depth         => (if Visible then Outer'Length else 0),
                                                     is_Definition => the_Uses (Each).is_Definition,
                                                     is_After      => the_Uses (Each).Line > Line);
                  begin
                     if Best = 0 or else best_Rank < the_Rank
                     then
                        Best      := Each;
                        best_Rank := the_Rank;
                     end if;
                  end;
               end if;
            end;
         end if;
      end loop;

      return Best;
   end chosen;



   function declared_At (Name : in String;   Line     : in Positive;
                                              the_Uses : in Use_Vector) return Natural
   is
      Best : constant Natural := chosen (Name, Line, Here => nearest (Line, the_Uses), the_Uses => the_Uses);
   begin
      return (if Best = 0 then 0 else the_Uses (Best).Line);
   end declared_At;



   function declaring_Lines (Name : in String;   the_Uses : in Use_Vector) return line_Vectors.Vector
   is
      use ada.Strings.fixed;

      Colons    : constant Natural := Index (Name, "::", Going => ada.Strings.Backward);
      Last_Part : constant String  := (if Colons = 0 then Name else Name (Colons + 2 .. Name'Last));

      Whole     : line_Vectors.Vector;
      Parts     : line_Vectors.Vector;


      function ends_with (Text : in String;   Suffix : in String) return Boolean
      is (Text'Length >= Suffix'Length and then Text (Text'Last - Suffix'Length + 1 .. Text'Last) = Suffix);

   begin
      for Each of the_Uses
      loop
         if Each.Names.contains (Last_Part)
         then
            declare
               Full : constant String := to_String (Each.Scope) & Last_Part;
            begin
               if        Full = Name
                 or else ends_with (Full, "::" & Name)     -- The Name leaves out scopes which the declaration is in.
               then
                  Whole.append (Each.Line);

               elsif     ends_with (Name, "::" & Full)     -- The declaration leaves out scopes which the Name has, as chosen takes it.
                 and then (   Index (Full, "::") /= 0
                           or Index (Name (Name'First .. Name'Last - Full'Length - 2), "::") = 0)
               then
                  Parts.append (Each.Line);
               end if;
            end;
         end if;
      end loop;

      return (if Whole.is_Empty then Parts else Whole);
   end declaring_Lines;



   function begun_At (Line : in Positive;   the_Uses : in Use_Vector) return Natural
   is
      Result : Natural := 0;
   begin
      for Each of the_Uses
      loop
         if Each.Line in Result + 1 .. Line
         then
            Result := Each.Line;
         end if;
      end loop;

      return Result;
   end begun_At;



   function derived_From (Class : in String;   the_Uses : in Use_Vector) return Filenames.Vector
   is
      Result : Filenames.Vector;


      function starts_with (Text : in String;   Prefix : in String) return Boolean
      is (Text'Length >= Prefix'Length and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);


      function ends_with (Text : in String;   Suffix : in String) return Boolean
      is (Text'Length >= Suffix'Length and then Text (Text'Last - Suffix'Length + 1 .. Text'Last) = Suffix);


      function plain (Base : in String) return String
      --
      -- Less its arguments, as 'B' of 'B<int>', and less a leading '::'.
      --
      is
         Last : constant Natural := (if ada.Strings.fixed.Index (Base, "<") = 0 then Base'Last
                                                                                 else ada.Strings.fixed.Index (Base, "<") - 1);
      begin
         return (if starts_with (Base (Base'First .. Last), "::") then Base (Base'First + 2 .. Last)
                                                                  else Base (Base'First .. Last));
      end plain;


      function is_Class (Base : in String;   Scope : in String) return Boolean
      --
      -- Whether the Base, as a class within the Scope names it, is the Class.
      --
      is
      begin
         return         Base = Class
                or else ends_with (Base, "::" & Class)                                                      -- The Class leaves out outer scopes,
                or else (         ends_with (Class, "::" & Base)                                            -- or the Base does, which the class is within.
                         and then starts_with (Scope, Class (Class'First .. Class'Last - Base'Length)));
      end is_Class;

   begin
      for Each of the_Uses
      loop
         if         Each.is_Definition     -- Which the body of a class template is not, as it is read as one declaration.
           and then Natural (Each.Names.Length) = 1
         then
            declare
               Name   : constant String  := Each.Names.first_Element;
               Kind   :          Natural := 0;     -- Where the Types have 'class' or 'struct',
               Named  :          Natural := 0;     -- and the Name after that.
               is_Of  :          Boolean := False;
            begin
               for Index in Each.Types.first_Index .. Each.Types.last_Index
               loop
                  declare
                     Word : constant String := Each.Types (Index);
                  begin
                     if    Kind = 0
                     then
                        if Word = "class" or Word = "struct"
                        then
                           Kind := Index;
                        end if;

                     elsif Named = 0
                     then
                        if Word = Name
                        then
                           Named := Index;
                        end if;

                     elsif is_Class (plain (Word), to_String (Each.Scope))     -- Of its bases, or a keyword, as 'public', which names no class.
                     then
                        is_Of := True;
                     end if;
                  end;
               end loop;

               if is_Of
               then
                  Result.append (to_String (Each.Scope) & Name);
               end if;
            end;
         end if;
      end loop;

      return Result;
   end derived_From;



   function declared_In (Name : in String;   the_Uses : in Use_Vector) return Match
   is
      use ada.Strings.fixed;

      Best   : constant Natural := chosen (Name, Line => 0, Here => 0, the_Uses => the_Uses);
      Colons : constant Natural := Index (Name, "::", Going => ada.Strings.Backward);
   begin
      if Best = 0
      then
         return (Line => 0,   Fit => Unfit,   Name => null_unbounded_String);
      end if;

      declare
         Full       : constant String  := to_String (the_Uses (Best).Scope) & (if Colons = 0 then Name else Name (Colons + 2 .. Name'Last));
         is_Body    : constant Boolean := the_Uses (Best).is_Definition;
         the_Fit    : constant Fit     := (if    Full = Name                                                                    then (if is_Body then exact_Body else Exact)
                                           elsif Full'Length > Name'Length and then Full (Full'Last - Name'Length - 1 .. Full'Last) = "::" & Name then (if is_Body then inner_Body else Inner)
                                           else                                                                                         Partly);
      begin
         return (Line => the_Uses (Best).Line,
                 Fit  => the_Fit,
                 Name => to_unbounded_String (Full));
      end;
   end declared_In;



   function named_At (Name : in String;   Plain : in String) return Natural
   is
      use ada.Strings.fixed;


      function passed_Over (Index : in Positive;   Within : in String) return Boolean
      --
      -- Whether the word at the Index is that of a directive, or the operator 'defined' of an
      -- '#if' or '#elif', or of the message of an '#error' or a '#warning', which need not be
      -- quoted, as ICU's urename.h has '#error ... is not defined', or within a string or a
      -- character literal, which ends with its line.
      --
      is
         First  : constant Positive := Positive'Max (ada.Strings.fixed.Index (Within (Within'First .. Index), [1 => LF], Going => ada.Strings.Backward) + 1,
                                                     Within'First);
         Cursor : Positive := First;


         procedure skip_Blanks
         is
         begin
            while Cursor < Index and then Within (Cursor) in ' ' | HT
            loop
               Cursor := Cursor + 1;
            end loop;
         end skip_Blanks;

      begin
         skip_Blanks;

         if Within (Cursor) = '#'
         then
            Cursor := Cursor + 1;
            skip_Blanks;

            declare
               word_End : Positive := Cursor;     -- Of the directive.
            begin
               while word_End < Index and then Header.is_Word (Within (word_End))
               loop
                  word_End := word_End + 1;
               end loop;

               if        Cursor = Index
                 or else Within (Cursor .. word_End - 1) in "error" | "warning"
                 or else (         Within (Cursor .. word_End - 1) in "if" | "elif"
                          and then Index + 6 <= Within'Last
                          and then Within (Index .. Index + 6) = "defined"
                          and then (Index + 7 > Within'Last or else not Header.is_Word (Within (Index + 7))))
               then
                  return True;
               end if;
            end;
         end if;

         while Cursor < Index
         loop
            if Within (Cursor) in '"' | '''
            then
               Cursor := Header.literal_End (Within, From => Cursor);

               if Cursor >= Index
               then
                  return True;
               end if;
            end if;

            Cursor := Cursor + 1;
         end loop;

         return False;
      end passed_Over;


      function first_Word (Within : in String) return Natural
      --
      -- Where the first of the Name as a word is Within, but where it is passed over, or zero.
      --
      is
         Found : Natural;
         From  : Positive := Within'First;
      begin
         while From <= Within'Last
         loop
            Found := Index (Within, Name, From => From);
            exit when Found = 0;

            if         (Found = Within'First                    or else not Header.is_Word (Within (Found - 1)))
              and then (Found + Name'Length - 1 = Within'Last   or else not Header.is_Word (Within (Found + Name'Length)))
              and then not passed_Over (Found, Within)
            then
               return Found;
            end if;

            From := Found + 1;
         end loop;

         return 0;
      end first_Word;

      function line_of (Index : in Positive;   Within : in String) return Positive
      is (1 + Count (Within (Within'First .. Index), [1 => LF]));


      function pasted_At return Natural
      --
      -- The first line which pastes the Name together, by a macro which joins a prefix or a suffix
      -- to its one parameter, or zero.
      --
      is
         Joins : Natural := Index (Plain, "##");
      begin
         while Joins /= 0
         loop
            declare
               First  : constant Natural  := Index (Plain (Plain'First .. Joins), [1 => LF], Going => ada.Strings.Backward) + 1;
               Ends   : constant Natural  := Index (Plain, [1 => LF], From => Joins);
               Line   :          String renames Plain ((if First = 1 then Plain'First else First) .. (if Ends = 0 then Plain'Last else Ends - 1));
               Cursor :          Positive := Line'First;


               procedure skip_Blanks
               is
               begin
                  while Cursor <= Line'Last and then Line (Cursor) in ' ' | HT
                  loop
                     Cursor := Cursor + 1;
                  end loop;
               end skip_Blanks;


               function takes (Word : in String) return Boolean
               is
               begin
                  skip_Blanks;

                  if         Line'Last - Cursor + 1 >= Word'Length
                    and then Line (Cursor .. Cursor + Word'Length - 1) = Word
                  then
                     Cursor := Cursor + Word'Length;
                     return True;
                  end if;

                  return False;
               end takes;


               function Word return String
               is
                  Start : Positive;
               begin
                  skip_Blanks;
                  Start := Cursor;

                  while Cursor <= Line'Last and then Header.is_Word (Line (Cursor))
                  loop
                     Cursor := Cursor + 1;
                  end loop;

                  return Line (Start .. Cursor - 1);
               end Word;


               function used_At (Macro : in String;   Part : in String) return Natural
               --
               -- The first line which gives the Macro the Part, as 'Macro (Part)'.
               --
               is
                  From  : Positive := Plain'First;
                  Found : Natural;
                  After : Positive;
               begin
                  loop
                     Found := (if From > Plain'Last then 0 else Index (Plain, Macro, From => From));
                     exit when Found = 0;

                     After := Found + Macro'Length;

                     if Found = Plain'First or else not Header.is_Word (Plain (Found - 1))
                     then
                        while After <= Plain'Last and then Plain (After) in ' ' | HT loop   After := After + 1;   end loop;

                        if After <= Plain'Last and then Plain (After) = '('
                        then
                           After := After + 1;
                           while After <= Plain'Last and then Plain (After) in ' ' | HT loop   After := After + 1;   end loop;

                           if         Plain'Last - After + 1 > Part'Length
                             and then Plain (After .. After + Part'Length - 1) = Part
                           then
                              After := After + Part'Length;
                              while After <= Plain'Last and then Plain (After) in ' ' | HT loop   After := After + 1;   end loop;

                              if After <= Plain'Last and then Plain (After) = ')'
                              then
                                 return line_of (Found, Plain);
                              end if;
                           end if;
                        end if;
                     end if;

                     From := Found + 1;
                  end loop;

                  return 0;
               end used_At;

            begin
               if takes ("#") and then takes ("define")
               then
                  declare
                     Macro     : constant String := Word;
                     Parameter : constant String := (if takes ("(") then Word else "");
                  begin
                     if Macro /= "" and then Parameter /= "" and then takes (")")
                     then
                        declare
                           Left  : constant String := Word;                              -- 'prefix ## x', or 'x ## suffix'.
                           Right : constant String := (if takes ("##") then Word else "");
                           Rest  : constant String := Line (Cursor .. Line'Last);
                           Found : Natural         := 0;
                        begin
                           if         (for all Each of Rest => Each in ' ' | HT | CR)     -- Nothing more, as for a line of CR LF.
                             and then Right /= ""
                           then
                              if         Right = Parameter
                                and then Left /= Parameter
                                and then Name'Length > Left'Length
                                and then Name (Name'First .. Name'First + Left'Length - 1) = Left
                              then
                                 Found := used_At (Macro, Name (Name'First + Left'Length .. Name'Last));

                              elsif      Left = Parameter
                                and then Name'Length > Right'Length
                                and then Name (Name'Last - Right'Length + 1 .. Name'Last) = Right
                              then
                                 Found := used_At (Macro, Name (Name'First .. Name'Last - Right'Length));
                              end if;

                              if Found /= 0
                              then
                                 return Found;
                              end if;
                           end if;
                        end;
                     end if;
                  end;
               end if;

               Joins := (if Ends = 0 then 0 else Index (Plain, "##", From => Ends));
            end;
         end loop;

         return 0;
      end pasted_At;

   begin
      if        Name = ""
        or else Index (Name, "::") /= 0
      then
         return 0;
      end if;

      declare
         Found : constant Natural := first_Word (Plain);
      begin
         return (if Found = 0 then pasted_At else line_of (Found, Plain));
      end;
   end named_At;



   function defined_At (Name : in String;   Line : in Positive;
                                             Text : in String) return Natural
   is
      use ada.Strings.fixed;


      function defines (the_Line : in String) return Boolean
      --
      -- Whether it is a '#define' of the macro of the Name.
      --
      is
         Cursor : Natural := the_Line'First;


         procedure skip_Blanks
         is
         begin
            while Cursor <= the_Line'Last and then the_Line (Cursor) in ' ' | HT
            loop
               Cursor := Cursor + 1;
            end loop;
         end skip_Blanks;


         function takes (Word : in String) return Boolean
         --
         -- Whether the Word is at the Cursor, which is then moved past it.
         --
         is
         begin
            if         the_Line'Last - Cursor + 1 >= Word'Length
              and then the_Line (Cursor .. Cursor + Word'Length - 1) = Word
            then
               Cursor := Cursor + Word'Length;
               return True;
            end if;

            return False;
         end takes;

      begin
         skip_Blanks;

         if not takes ("#")
         then
            return False;
         end if;

         skip_Blanks;

         if        not takes ("define")
           or else Cursor > the_Line'Last
           or else the_Line (Cursor) not in ' ' | HT
         then
            return False;
         end if;

         skip_Blanks;

         return          takes (Name)
                and then (Cursor > the_Line'Last or else not Header.is_Word (the_Line (Cursor)));
      end defines;


      First  : Natural  := 0;     -- Of the lines which define it.
      Number : Positive := 1;     -- That of the line which begins at the Start.
      Start  : Positive := Text'First;
      Last   : Natural;
   begin
      if Name = ""
      then
         return 0;
      end if;

      while Start <= Text'Last
      loop
         Last := Index (Text, [1 => LF], From => Start);
         Last := (if Last = 0 then Text'Last else Last - 1);

         if         Number /= Line
           and then defines (Text (Start .. Last))
         then
            if Number > Line
            then
               return Number;
            end if;

            First := (if First = 0 then Number else First);
         end if;

         Start  := Last + 2;
         Number := Number + 1;
      end loop;

      return First;
   end defined_At;



   function Distance (From : in String;   To : in String) return Natural
   --
   -- How many letters must be added, taken out, changed, or swapped with the next, to make To
   -- of From, where none is changed twice: the optimal string alignment distance.
   --
   is
      type Row is array (0 .. To'Length) of Natural;

      before_Last : Row;
      Last        : Row;
      This        : Row;
   begin
      for Each in Row'Range
      loop
         Last (Each) := Each;
      end loop;

      before_Last := Last;

      for I in 1 .. From'Length
      loop
         This (0) := I;

         for J in 1 .. To'Length
         loop
            declare
               A : Character renames From (From'First + I - 1);
               B : Character renames To   (To'First   + J - 1);
            begin
               This (J) := Natural'Min (Natural'Min (Last (J) + 1,  This (J - 1) + 1),
                                        Last (J - 1) + (if A = B then 0 else 1));

               if         I > 1
                 and then J > 1
                 and then A = To   (To'First   + J - 2)
                 and then B = From (From'First + I - 2)
               then
                  This (J) := Natural'Min (This (J), before_Last (J - 2) + 1);
               end if;
            end;
         end loop;

         before_Last := Last;
         Last        := This;
      end loop;

      return Last (To'Length);
   end Distance;



   procedure for_each_Macro (Plain : in String;   Act : not null access procedure (Name : in String))
   --
   -- Calls Act with the name of each macro which the Plain text of a header defines, by a
   -- '#define', in turn.
   --
   is
      use ada.Strings.fixed;

      Cursor : Natural := Plain'First;
   begin
      loop     -- For each '#define'.
         Cursor := (if Cursor > Plain'Last then 0 else Index (Plain, "#", From => Cursor));
         exit when Cursor = 0;

         declare
            First : Positive := Cursor + 1;
            Last  : Natural;
         begin
            while First <= Plain'Last and then Plain (First) in ' ' | HT
            loop
               First := First + 1;
            end loop;

            if         First + 6 <= Plain'Last
              and then Plain (First .. First + 5) = "define"
              and then Plain (First + 6) in ' ' | HT
            then
               First := First + 7;

               while First <= Plain'Last and then Plain (First) in ' ' | HT
               loop
                  First := First + 1;
               end loop;

               Last := First - 1;

               while Last < Plain'Last and then Header.is_Word (Plain (Last + 1))
               loop
                  Last := Last + 1;
               end loop;

               if Last >= First
               then
                  Act (Plain (First .. Last));
               end if;
            end if;

            Cursor := First;
         end;
      end loop;
   end for_each_Macro;



   function declaration_Text (Text : in String;   Line : in Positive;
                                                   Most : in Positive := 4) return String
   is
      use ada.Strings.fixed;

      Start  : Positive := Text'First;
      Indent : Natural  := 0;
      Result : unbounded_String;
   begin
      for Each in 2 .. Line     -- To the start of the Line.
      loop
         declare
            Ends : constant Natural := (if Start > Text'Last then 0 else Index (Text, [1 => LF], From => Start));
         begin
            if Ends = 0
            then
               return "";
            end if;

            Start := Ends + 1;
         end;
      end loop;

      for Count in 1 .. Most
      loop
         exit when Start > Text'Last;

         declare
            Ends  : constant Natural := Index (Text, [1 => LF], From => Start);
            Last  : constant Natural := (if Ends = 0 then Text'Last else Ends - 1);
            This  : constant String  := Text (Start .. (if Last >= Start and then Text (Last) = CR then Last - 1 else Last));
            Blank :          Natural := 0;
         begin
            while Blank < This'Length and then This (This'First + Blank) in ' ' | HT
            loop
               Blank := Blank + 1;
            end loop;

            if Count = 1
            then
               Indent := Blank;
            else
               append (Result, LF);
            end if;

            append (Result, This (This'First + Natural'Min (Blank, Indent) .. This'Last));

            exit when Ends = 0
              or else Index (This, ";") /= 0
              or else Index (This, "{") /= 0;

            Start := Ends + 1;
         end;
      end loop;

      return to_String (Result);
   end declaration_Text;



   function declared_Names (the_Uses : in Use_Vector;   Plain : in String) return Header.Name_Set
   is
      Result : Header.Name_Set;


      procedure add (Name : in String)
      is
      begin
         Result.include (Name);
      end add;

   begin
      for Each of the_Uses
      loop
         for each_Name of Each.Names
         loop
            if not is_Keyword (each_Name)     -- As 'const' of 'int f () const;', which Uses takes for a name.
            then
               Result.include (to_String (Each.Scope) & each_Name);
            end if;
         end loop;
      end loop;

      for_each_Macro (Plain, add'Access);
      return Result;
   end declared_Names;



   procedure add_near_Names (Name : in     String;   the_Uses : in Use_Vector;
                                                      Plain    : in String;
                                                      To       : in out near_Vectors.Vector)
   is
      use ada.Strings.fixed;

      Colons : constant Natural := Index (Name, "::", Going => ada.Strings.Backward);
      Scope  : constant String  := (if Colons = 0 then "" else Name (Name'First .. Colons + 1));
      Part   : constant String  := Name (Name'First + Scope'Length .. Name'Last);


      function Allowed (Length : in Natural) return Positive
      is (Integer'Min (3, Integer'Max (1, Length / 4)));     -- The distance of a near name, at most.


      procedure add (Full : in String;   Distance : in Positive)
      --
      -- In its place among those of To, unless it is there already.
      --
      is
         Site : Positive := To.first_Index;
      begin
         for Each of To
         loop
            if Each.Name = Full
            then
               return;
            end if;
         end loop;

         while         Site <= To.last_Index
           and then (        To (Site).Distance < Distance
                     or else (To (Site).Distance = Distance and then To (Site).Name < Full))
         loop
            Site := Site + 1;
         end loop;

         if Site <= most_Near
         then
            To.insert (Before   => Site,
                       New_Item => Near' (to_unbounded_String (Full), Distance));

            if Natural (To.Length) > most_Near
            then
               To.delete_Last;
            end if;
         end if;
      end add;


      function last_Parts (Scope : in String;   Count : in Natural) return String
      --
      -- Those of the Scope, as 'b::c::' of 'a::b::c::' for two.
      --
      is
         First : Natural := Scope'Last + 1;
      begin
         for Each in 1 .. Count
         loop
            First := Index (Scope (Scope'First .. First - 3), "::", Going => ada.Strings.Backward);
            First := (if First = 0 then Scope'First else First + 2);
         end loop;

         return Scope (First .. Scope'Last);
      end last_Parts;


      procedure consider (Full : in String)
      --
      -- Adds the Full name of a declaration or a macro, where it is near, as the Name has it: with
      -- the outer scopes which the Name has, and without those which it leaves out, as the lookup
      -- of a name takes either (declared_In).
      --
      is
         its_Colons : constant Natural := Index (Full, "::", Going => ada.Strings.Backward);
         its_Scope  : constant String  := (if its_Colons = 0 then "" else Full (Full'First .. its_Colons + 1));
         its_Part   : constant String  := Full (Full'First + its_Scope'Length .. Full'Last);

         Common     : constant Natural := Natural'Min (Count (Scope, "::"), Count (its_Scope, "::"));     -- The scopes which are compared, the innermost.
         Tail       : constant String  := last_Parts (Scope,     Common);
         its_Tail   : constant String  := last_Parts (its_Scope, Common);
         Head       : constant String  := Scope (Scope'First .. Scope'Last - Tail'Length);                -- The outer scopes which the declaration leaves out.
      begin
         if         its_Scope = ""
           and then Count (Scope, "::") > 1     -- That of a member is not a name outside the scopes.
         then
            return;
         end if;

         if         Tail = its_Tail
           and then its_Part /= Part
           and then abs (its_Part'Length - Part'Length) <= Allowed (Part'Length)
         then
            declare
               Apart : constant Natural := Distance (Part, its_Part);
            begin
               if Apart <= Allowed (Part'Length)
               then
                  add (Scope & its_Part, Apart);
               end if;
            end;

         elsif      its_Part = Part
           and then Tail    /= its_Tail
           and then abs (its_Tail'Length - Tail'Length) <= Allowed (Tail'Length)
         then
            declare
               Apart : constant Natural := Distance (Tail, its_Tail);
            begin
               if Apart <= Allowed (Tail'Length)
               then
                  add (Head & its_Tail & Part, Apart);
               end if;
            end;
         end if;
      end consider;


   begin
      if Part = ""
      then
         return;
      end if;

      for Each of the_Uses
      loop
         for each_Name of Each.Names
         loop
            consider (to_String (Each.Scope) & each_Name);
         end loop;
      end loop;

      if Scope = ""     -- A macro has no scope.
      then
         for_each_Macro (Plain, consider'Access);
      end if;
   end add_near_Names;



   ------------
   --- Contents
   --

   function Contents (Text : in String;   is_CPP : in Boolean;
                                           Ahead  : in Header.Known_Macros := (others => <>)) return Content
   is
      Self    : constant Source := to_Source (Header.as_Seen (Text, is_CPP, Ahead));
      Result  :          Content;
      Seen    :          array (Kind) of Header.Name_Set;     -- The names of the Result, so that each is added once.
      Filled  :          Header.Name_Set;                     -- The scopes of the classes which have a data member, as 'geo::Point::',
      Classes :          Filenames.Vector;                    -- and the classes, which are empty where they have no such member.


      procedure add (Name : in String;   To : in Kind)
      is
      begin
         if not Seen (To).contains (Name)
         then
            Seen (To).insert (Name);
            Result.Names (To).append (Name);
         end if;
      end add;


      function is_Macro_Name (Word : in String) return Boolean
      --
      -- Of capitals, digits and '_' alone, as the name of a macro is by custom, rather than that
      -- of a function, as 'G_DEPRECATED_FOR' and 'PNG_EXPORT' are.
      --
      is (for all Each of Word => Each in 'A' .. 'Z' | '0' .. '9' | '_');


      function is_Reserved (Word : in String) return Boolean
      --
      -- A keyword, or a name which begins with '__', which the compiler and its library keep for
      -- themselves, as '__attribute__' and '__declspec'.
      --
      is (        is_Keyword (Word)
          or else (Word'Length > 2 and then Word (Word'First .. Word'First + 1) = "__"));


      function is_Data (First, Last : in Positive) return Boolean
      --
      -- Whether the statement, within a class, declares a data member: not a function, but for
      -- a pointer to one, as 'int (*f) (int);', nor a type, as 'struct N;' or 'enum class E : int;',
      -- a friend or a 'static' member, which is no part of an object.
      --
      is
         Depth : Natural := 0;     -- Of the angle brackets which the token is within, as of 'std::function<void (int)>'.


         function declares_Type return Boolean
         is
            Name : Positive := First + 1;
         begin
            if         Image (Self, First) = "enum"
              and then Image (Self, Name)  in "class" | "struct"
            then
               Name := Name + 1;
            end if;

            return     Image (Self, First) in "struct" | "class" | "union" | "enum"
              and then Name < Last     -- Of a header which ends so, as 'struct S { struct;'.
              and then Image (Self, Name + 1) in ";" | ":";     -- Of the underlying type of an enumeration.
         end declares_Type;

      begin
         if        Image (Self, Last) /= ";"
           or else Image (Self, First) in "typedef" | "using" | "friend" | "template"
           or else (Image (Self, First) = "enum" and then Find (Self, "{", First, Last) /= 0)
           or else declares_Type
           or else Find (Self, "static", First, Last) /= 0
         then
            return False;
         end if;

         for Each in First .. Last - 1
         loop
            declare
               Word : constant String := Image (Self, Each);
            begin
               if    Word = "<" then   Depth := Depth + 1;
               elsif Word = ">" then   Depth := (if Depth = 0 then 0 else Depth - 1);

               elsif Depth > 0
               then
                  null;

               elsif Word = "operator"
               then
                  return False;

               elsif Word = "("
               then
                  return Image (Self, Each + 1) = "*";

               elsif Word in "=" | "["     -- A value, as of 'int a = f (1);', or an array, as of 'char s [sizeof (int)];'.
               then
                  return True;
               end if;
            end;
         end loop;

         return True;
      end is_Data;


      procedure read_Typedef (First, Last : in Positive;   Scope : in String)
      --
      -- Of a structure or an enumeration which the typedef defines, as 'typedef struct { ... }
      -- Foo, *FooPtr;', by the first name which it gives, as swig4ada binds it by that, but one
      -- of an attribute, as of '__attribute__ ((packed))'. Any other type an '%import' gives as
      -- well.
      --
      is
         Opening : constant Natural := Find (Self, "{", First, Last);
         Key     :          Natural := 0;
         Name    :          Natural := 0;
         Depth   :          Natural := 0;     -- Of the parentheses which the token is within.
      begin
         if Opening = 0
         then
            return;
         end if;

         for Each in First .. Opening - 1
         loop
            if Image (Self, Each) in "struct" | "union" | "class" | "enum"
            then
               Key := Each;
               exit;
            end if;
         end loop;

         for Each in partner_of (Self, Opening) + 1 .. Last - 1
         loop
            if Image (Self, Each) = "("
            then
               Depth := Depth + 1;

            elsif Image (Self, Each) = ")"
            then
               Depth := (if Depth = 0 then 0 else Depth - 1);

            elsif      Depth = 0
              and then is_Identifier (Self, Each)
              and then not is_Reserved (Image (Self, Each))
            then
               Name := Each;
               exit;
            end if;
         end loop;

         if Key /= 0 and then Name /= 0
         then
            add (Scope & Image (Self, Name), To => (if Image (Self, Key) = "enum" then Enumerations else Structures));

            if         Image (Self, Key) /= "enum"
              and then Find (Self, ";", Opening, partner_of (Self, Opening)) = 0     -- Its members are within the typedef.
            then
               Filenames.add (Scope & Image (Self, Name), To => Result.Empty);
            end if;
         end if;
      end read_Typedef;


      procedure read_Enumeration (Key, Last : in Positive;   Scope : in String)
      --
      -- Of 'enum E { ... };', or 'enum class E : int { ... };', whose 'enum' is at the Key. Where it
      -- has no name, its literals are taken for constants, which an '%import' does not give.
      --
      is
         Opening : constant Positive := Find (Self, "{", Key, Last);
         Name    :          Natural  := 0;
         Depth   :          Natural  := 0;     -- Of the parentheses which the value of a literal has.
      begin
         for Each in Key + 1 .. Opening - 1
         loop
            exit when Image (Self, Each) = ":";     -- The type which it is of.

            if is_Identifier (Self, Each)     -- The last, past a 'class' or 'struct'.
            then
               Name := Each;
            end if;
         end loop;

         if Name /= 0
         then
            add (Scope & Image (Self, Name), To => Enumerations);
            return;
         end if;

         for Each in Opening + 1 .. partner_of (Self, Opening) - 1
         loop
            if Image (Self, Each) = "("
            then
               Depth := Depth + 1;

            elsif Image (Self, Each) = ")"
            then
               Depth := (if Depth = 0 then 0 else Depth - 1);

            elsif      Depth = 0
              and then is_Identifier (Self, Each)
              and then Image (Self, Each - 1) in "{" | ","     -- Not a name which a value has.
            then
               add (Scope & Image (Self, Each), To => Constants);
            end if;
         end loop;
      end read_Enumeration;


      procedure read_Declaration (First, Last : in Positive;   Scope : in String)
      --
      -- Of a function, by the first name which its parameters follow, but that of a macro, or
      -- one which the compiler keeps for itself, as of 'G_DEPRECATED_FOR (f) int g (void)
      -- __attribute__ ((pure));', or that of a member, or an operator, outside its class, as of
      -- 'int Foo::f () { ... }', which is bound with the class, and not past a ':', after which
      -- a constructor has the members which it gives values to. Where there is none, but there
      -- is a macro, as of png's 'PNG_EXPORT (1, int, png_f, (void));', the last, as one ahead
      -- of it may be of an attribute, it is taken to make a declaration. Else of variables, of
      -- which there may be several, as of 'int a, *b, (*c) (int);'. One which is 'const' and has a value, but not 'extern', is a constant in C++,
      -- which gives it no symbol outside its file, but a variable in C, but where it is 'static'
      -- too, and not an array. Any other which is 'static' has no symbol, so is not bound.
      --
      is
         is_Static : constant Boolean :=         Find (Self, "static",    First, Last) /= 0;
         is_Extern : constant Boolean :=         Find (Self, "extern",    First, Last) /= 0;
         is_Const  : constant Boolean :=         Find (Self, "const",     First, Last) /= 0
                                         or else Find (Self, "constexpr", First, Last) /= 0;
         has_Value : constant Boolean :=         Find (Self, "=",         First, Last) /= 0;

         Depth     : Natural := 0;           -- Of the brackets which the token is within.
         in_Value  : Boolean := False;       -- From an '=' to the ',' after it.
         Macro     : Natural := 0;
      begin
         for Each in First .. Last - 1
         loop
            declare
               Word : constant String := Image (Self, Each);
            begin
               if Word in "(" | "[" | "{"
               then
                  Depth := Depth + 1;

               elsif Word in ")" | "]" | "}"
               then
                  Depth := (if Depth = 0 then 0 else Depth - 1);

               elsif Depth = 0 and then Word in "=" | ":"     -- The value of a variable, which may call a function.
               then
                  exit;

               elsif      Depth = 0
                 and then is_Identifier (Self, Each)
                 and then Image (Self, Each + 1) = "("
                 and then not (Each > First and then Image (Self, Each - 1) in "::" | "operator")
               then
                  if is_Macro_Name (Word)
                  then
                     Macro := Each;

                  elsif not is_Reserved (Word)
                  then
                     add (Scope & Word, To => Functions);
                     return;
                  end if;
               end if;
            end;
         end loop;

         if Macro /= 0
         then
            Result.by_Macros := Result.by_Macros + 1;
            Filenames.add (Image (Self, Macro), To => Result.Macros);
            return;
         end if;

         Depth := 0;

         for Each in First .. Last - 1
         loop
            declare
               Word : constant String := Image (Self, Each);
            begin
               if Word in "(" | "[" | "{"
               then
                  Depth := Depth + 1;

               elsif Word in ")" | "]" | "}"
               then
                  Depth := (if Depth = 0 then 0 else Depth - 1);

               elsif Depth = 0 and then Word = "="
               then
                  in_Value := True;

               elsif Depth = 0 and then Word = ","
               then
                  in_Value := False;

               elsif      not in_Value
                 and then is_Identifier (Self, Each)
                 and then not is_Reserved (Word)
                 and then (        Each > First                                                    -- A variable has a type ahead of its name, so a macro alone,
                           or else (First > 1 and then Image (Self, First - 1) = "}"))             -- as 'FOO_DECLARE;', is passed over, but where the type ends there.
                 and then Image (Self, Each - 1) not in "struct" | "union" | "class" | "enum" | "::"     -- Not that of a type, as of 'struct Foo;'.
                 and then (        (Depth = 0 and then Image (Self, Each + 1) in ";" | "," | "=" | "[")
                           or else (         Depth = 1                                                       -- A pointer to a function, as '(*c)'.
                                    and then Each > First + 1
                                    and then Image (Self, Each - 1) = "*"
                                    and then Image (Self, Each - 2) = "("
                                    and then Image (Self, Each + 1) = ")"))
               then
                  if         is_Const
                    and then has_Value
                    and then not is_Extern
                    and then (        is_CPP
                              or else (is_Static and then Image (Self, Each + 1) /= "["))
                  then
                     add (Scope & Word, To => Constants);

                  elsif not is_Static
                  then
                     add (Scope & Word, To => Variables);
                  end if;
               end if;
            end;
         end loop;
      end read_Declaration;


      procedure read (the_Statement : in Statement)
      is
         First : constant Positive := the_Statement.First;
         Last  : constant Positive := the_Statement.Last;
         Scope : constant String   := to_String (the_Statement.Scope);
         Key   :          Natural;
      begin
         if         the_Statement.in_Class
           and then is_Data (First, Last)
         then
            Filled.include (Scope);
         end if;

         if        the_Statement.in_Class                            -- It is bound with its class.
           or else Find (Self, "template", First, Last) /= 0         -- Only '%template' binds it.
           or else Image (Self, First) in "using" | "namespace"          -- As 'namespace fs = std::filesystem;', which declares no variable.
           or else ada.Strings.fixed.Head (Scope, 5) = "std::"       -- Of the standard library, which the library files of swig4ada bind.
         then
            return;
         end if;

         if Find (Self, "typedef", First, Last) /= 0
         then
            read_Typedef (First, Last, Scope);
            return;
         end if;

         if Image (Self, Last) = "{"
         then
            Key := class_Key (Self, First, Last);

            if         Key /= 0
              and then Find (Self, "(", Key, Last - 1) = 0     -- Not 'struct S *f (int) {', whose 'struct' is that of what it returns.
            then
               declare
                  Name : constant Natural := class_Name (Self, Key, Last);
               begin
                  if Name /= 0
                  then
                     add           (Scope & Image (Self, Name), To => Structures);
                     Filenames.add (Scope & Image (Self, Name), To => Classes);     -- An imported class has the members of its base, as swig4ada derives it from that of the base.
                  end if;
               end;

               return;
            end if;

         else
            Key := Find (Self, "enum", First, Last);

            if         Key /= 0
              and then Find (Self, "{", Key, Last) /= 0
            then
               read_Enumeration (Key, Last, Scope);
               return;
            end if;
         end if;

         read_Declaration (First, Last, Scope);
      end read;


      function is_Constant (Value : in String) return Boolean
      --
      -- Whether the Value of a macro is an expression which swig4ada works out: of literals, of
      -- constants found before, of the names of fundamental types, as in a cast, and of operators,
      -- as '((int) A + 1)'. Not one which is empty, nor which has other names.
      --
      is
         Cursor     : Positive := Value'First;
         has_Number : Boolean  := False;     -- Or a literal, or a constant.
      begin
         while Cursor <= Value'Last
         loop
            if Value (Cursor) in '"' | '''
            then
               Cursor     := Header.literal_End (Value, From => Cursor) + 1;
               has_Number := True;

            elsif Header.is_Word (Value (Cursor))
            then
               declare
                  Last : Positive := Cursor;
               begin
                  while Last < Value'Last and then Header.is_Word (Value (Last + 1))
                  loop
                     Last := Last + 1;
                  end loop;

                  if        Value (Cursor) in '0' .. '9'
                    or else Seen (Constants).contains (Value (Cursor .. Last))
                  then
                     has_Number := True;

                  elsif not is_Fundamental (Value (Cursor .. Last))
                  then
                     return False;
                  end if;

                  Cursor := Last + 1;
               end;

            elsif Value (Cursor) in ' ' | HT | CR | '(' | ')' | '+' | '-' | '*' | '/' | '%' | '<' | '>'
                                  | '&' | '|' | '^' | '~' | '!' | '?' | ':' | '=' | '.'
            then
               Cursor := Cursor + 1;

            else
               return False;
            end if;
         end loop;

         return has_Number;
      end is_Constant;


      procedure read_Macros
      --
      -- Those of a '#define' of a constant (is_Constant). Not one of parameters.
      --
      is
         use ada.Strings.fixed;

         Code   : String renames Self.Code;
         Cursor : Positive := Code'First;
      begin
         while Cursor <= Code'Last
         loop
            declare
               line_End : constant Natural := Index (Code, [1 => LF], From => Cursor);
               Line     : constant String  := Code (Cursor .. (if line_End = 0 then Code'Last else line_End - 1));
               Hash     : constant Natural := Index_Non_Blank (Line);
               Next     :          Natural;
               Last     :          Natural;
            begin
               if         Hash /= 0
                 and then Line (Hash) = '#'
               then
                  Next := Index_Non_Blank (Line (Hash + 1 .. Line'Last));

                  if         Next /= 0
                    and then Next + 6 <= Line'Last
                    and then Line (Next .. Next + 5) = "define"
                    and then Line (Next + 6) in ' ' | HT
                  then
                     Next := Index_Non_Blank (Line (Next + 6 .. Line'Last));
                     Last := (if Next = 0 then 0 else Next - 1);

                     while Last /= 0 and then Last < Line'Last and then Header.is_Word (Line (Last + 1))
                     loop
                        Last := Last + 1;
                     end loop;

                     if         Last /= 0
                       and then Last >= Next
                       and then (Last = Line'Last or else Line (Last + 1) /= '(')     -- Not a macro of parameters.
                       and then is_Constant (Line (Last + 1 .. Line'Last))
                     then
                        add (Line (Next .. Last), To => Constants);
                     end if;
                  end if;
               end if;

               exit when line_End = 0;
               Cursor := line_End + 1;
            end;
         end loop;
      end read_Macros;

   begin
      for Each of Self.the_Statements
      loop
         read (Each);
      end loop;

      for Each of Classes
      loop
         if not Filled.contains (Each & "::")
         then
            Filenames.add (Each, To => Result.Empty);
         end if;
      end loop;

      read_Macros;
      return Result;
   end Contents;



   function Summary (the_Content : in Content;   most_Names : in Natural := 0) return String
   is
      Parts  : Filenames.Vector;
      Result : unbounded_String;


      procedure add (Count : in Natural;   One   : in String;
                                           Many  : in String;
                                           Names : in Filenames.Vector)
      is
         Part : unbounded_String;
      begin
         if Count = 0
         then
            return;
         end if;

         Part := to_unbounded_String (if Count = 1 then One
                                                   else ada.Strings.fixed.trim (Count'Image, ada.Strings.Left) & " " & Many);

         if most_Names > 0
         then
            append (Part, " (");

            for Each in Names.first_Index .. Names.last_Index
            loop
               if Each > most_Names
               then
                  append (Part, ", ...");
                  exit;
               end if;

               append (Part, (if Each = Names.first_Index then "" else ", ") & Names (Each));
            end loop;

            append (Part, ")");
         end if;

         Parts.append (to_String (Part));
      end add;

   begin
      for Each in included_Kind
      loop
         add (Natural (the_Content.Names (Each).Length),
              One   => (case Each is
                           when Functions => "a function",
                           when Variables => "a variable",
                           when Constants => "a constant"),
              Many  => (case Each is
                           when Functions => "functions",
                           when Variables => "variables",
                           when Constants => "constants"),
              Names => the_Content.Names (Each));
      end loop;

      add (the_Content.by_Macros, One   => "a declaration by a macro",
                                  Many  => "declarations by macros",
                                  Names => the_Content.Macros);

      for Each in Parts.first_Index .. Parts.last_Index
      loop
         append (Result, (if    Each = Parts.first_Index then ""
                          elsif Each = Parts.last_Index  then " and "
                          else                                ", ")
                         & Parts (Each));
      end loop;

      return to_String (Result);
   end Summary;


end swig4ada_GUI.Declaration;
