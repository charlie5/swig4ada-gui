with
     ada.Characters.handling,
     ada.Strings.fixed,
     ada.Strings.maps;


package body swig4ada_GUI.Template
is
   use
        swig4ada_GUI.Filenames,

        ada.Strings.fixed,
        ada.Strings.unbounded;


   function begins_with (Text : in String;   Start : in String) return Boolean
   is (        Text'Length                >= Start'Length
       and then Head (Text, Start'Length)  = Start);

   function ends_with   (Text : in String;   Ending : in String) return Boolean
   is (        Text'Length                 >= Ending'Length
       and then Tail (Text, Ending'Length)  = Ending);

   function trimmed     (Text : in String) return String
   is (trim (Text, ada.Strings.Both));


   function last_Name (Name : in String) return String
   --
   -- 'Bar' for 'foo::Bar'.
   --
   is
      Colons : constant Natural := Index (Name, "::", Going => ada.Strings.Backward);
   begin
      return (if Colons = 0 then Name else Name (Colons + 2 .. Name'Last));
   end last_Name;


   function Scope_of (Name : in String) return String
   is (Name (Name'First .. Name'Last - last_Name (Name)'Length));



   ---------
   --- Table
   --

   procedure add (Filename : in String;   Names : in     Declaration.Name_Vector;
                                          To    : in out Table)
   is
   begin
      for Each of Names
      loop
         declare
            Name    : constant String     := to_String (Each.Name);
            Colons  :          Natural    := Index (Name, "::");
            is_New  : constant Boolean    := not To.Types.contains (Name);
            the_New : constant Known_Type := (Each, to_unbounded_String (Filename));
         begin
            if        is_New
              or else (Each.is_Defined and then not To.Types (Name).Declared.is_Defined)
            then
               To.Types.include (Name, the_New);
            end if;

            To.plain_Names.include (ada.Characters.handling.to_Lower (last_Name (Name)));

            while         is_New
                 and then Colons /= 0
            loop
               declare
                  short_Name : String renames Name (Colons + 2 .. Name'Last);
               begin
                  To.short_Names.include (short_Name,
                                          (if To.short_Names.contains (short_Name) then "" else Name));
               end;

               Colons := Index (Name, "::", From => Colons + 2);
            end loop;
         end;
      end loop;
   end add;



   procedure read_Namespace (swig_Type : in String;   To : in out Table)
   is
      First : Positive := swig_Type'First;
   begin
      for Each in swig_Type'Range
      loop
         if not (Header.is_Word (swig_Type (Each)) or else swig_Type (Each) = ':')
         then
            First := Each + 1;

         elsif        Each = swig_Type'Last
              or else not (Header.is_Word (swig_Type (Each + 1)) or else swig_Type (Each + 1) = ':')
         then
            declare
               Name   : String           renames swig_Type (First .. Each);
               Colons : constant Natural :=      Index (Name, "::");


               function is_Hidden (Name : in String) return Boolean
               is (         To.Types.contains (Name)
                   and then To.Types (Name).Declared.is_Hidden);

            begin
               if is_Hidden (Name)
               then
                  To.has_Space := True;     -- Some messages leave the namespace out, so one which has it is heeded over this.

               elsif         Colons /= 0
                    and then is_Hidden (Name (Colons + 2 .. Name'Last))
               then
                  To.has_Space := True;
                  To.Namespace := to_unbounded_String (Name (Name'First .. Colons + 1));
               end if;
            end;
         end if;
      end loop;
   end read_Namespace;



   function has (Self : in Table;   Name : in String) return Boolean
   is
   begin
      return Self.plain_Names.contains (ada.Characters.handling.to_Lower (Name));
   end has;



   function full_Name (Name : in String;   Scope  : in String;
                                           Within : in Table) return String
   --
   -- That of the type which the Name is of when it is used in the Scope, or "" when there is none.
   --
   is
      Outer : unbounded_String := to_unbounded_String (Scope);
   begin
      if begins_with (Name, "::")
      then
         return full_Name (Name (Name'First + 2 .. Name'Last), "", Within);
      end if;

      loop
         if Within.Types.contains (to_String (Outer) & Name)
         then
            return to_String (Outer) & Name;
         end if;

         exit when Outer = "";
         Outer := to_unbounded_String (Scope_of (Slice (Outer, 1, Length (Outer) - 2)));
      end loop;

      if Within.short_Names.contains (Name)     -- As 'using namespace' lets it be used, and as some messages have it.
      then
         return Within.short_Names (Name);
      end if;

      if         Within.Namespace /= ""
        and then begins_with (Name, to_String (Within.Namespace))
      then
         declare
            hidden_Name : String renames Name (Name'First + Length (Within.Namespace) .. Name'Last);
         begin
            return (if Within.Types.contains (hidden_Name) then hidden_Name else "");
         end;
      end if;

      return "";
   end full_Name;



   function Spelling (Name : in String;   Within : in Table) return String
   --
   -- What an interface file must call the type, or "" when that is not known.
   --
   is (if    not Within.Types (Name).Declared.is_Hidden then Name
       elsif not Within.has_Space                       then ""
       else                                                  to_String (Within.Namespace) & Name);



   function is_in_Template (Name : in String;   Within : in Table) return Boolean
   --
   -- Whether the type is declared within a template, so that each instance has its own.
   --
   is
      Colons : Natural := Index (Name, "::");
   begin
      while Colons /= 0
      loop
         declare
            Outer : String renames Name (Name'First .. Colons - 1);
         begin
            if         Within.Types.contains (Outer)
              and then Within.Types (Outer).Declared.is_Template
            then
               return True;
            end if;
         end;

         Colons := Index (Name, "::", From => Colons + 2);
      end loop;

      return False;
   end is_in_Template;



   ----------
   --- Pieces
   --

   function Arguments (Text : in String) return Filenames.Vector
   --
   -- The parts which the Text has between commas, but for those within brackets.
   --
   is
      Result : Filenames.Vector;
      First  : Positive := Text'First;
      Depth  : Natural  := 0;
   begin
      for Each in Text'Range
      loop
         case Text (Each)
         is
            when '(' | '<' =>
               Depth := Depth + 1;

            when ')' | '>' =>
               Depth := Natural'Max (Depth, 1) - 1;

            when ',' =>
               if Depth = 0
               then
                  Result.append (trimmed (Text (First .. Each - 1)));
                  First := Each + 1;
               end if;

            when others =>
               null;
         end case;
      end loop;

      if trimmed (Text (First .. Text'Last)) /= ""
      then
         Result.append (trimmed (Text (First .. Text'Last)));
      end if;

      return Result;
   end Arguments;



   function Closer (Text : in String;   Opener : in Positive) return Natural
   --
   -- Where the bracket which is at the 'Opener' is closed, or 0 when it is not.
   --
   is
      Depth : Natural := 0;
   begin
      for Each in Opener .. Text'Last
      loop
         if Text (Each) in '(' | '<'
         then
            Depth := Depth + 1;

         elsif Text (Each) in ')' | '>'
         then
            Depth := Depth - 1;

            if Depth = 0
            then
               return Each;
            end if;
         end if;
      end loop;

      return 0;
   end Closer;



   function to_CPP (swig_Type : in String) return String
   is
      function all_of (List : in String) return String
      --
      -- The arguments of a template or a function, or "?" when one can not be written.
      --
      is
         Result : unbounded_String;
      begin
         for Each of Arguments (List)
         loop
            if to_CPP (Each) = ""
            then
               return "?";
            end if;

            append (Result, (if Result = "" then "" else ", ") & to_CPP (Each));
         end loop;

         return to_String (Result);
      end all_of;


      function Rest (Start : in String) return String
      is (swig_Type (swig_Type'First + Start'Length .. swig_Type'Last));


      function pointer_to (Pointed : in String;   Mark : in String) return String
      is (if Pointed = "" then "" else Pointed & Mark);

   begin
      if swig_Type = ""
      then
         return "";

      elsif begins_with (swig_Type, "p.")
      then
         return pointer_to (to_CPP (Rest ("p.")), "*");

      elsif begins_with (swig_Type, "r.")
      then
         return pointer_to (to_CPP (Rest ("r.")), "&");

      elsif begins_with (swig_Type, "q(const).")
      then
         declare
            the_Type : String renames Rest ("q(const).");
         begin
            return (if    to_CPP (the_Type) = ""       then ""
                    elsif begins_with (the_Type, "p.") then to_CPP (the_Type) & " const"
                    else                                    "const " & to_CPP (the_Type));
         end;

      elsif begins_with (swig_Type, "f(")
      then
         declare
            Last : constant Natural := Closer (swig_Type, Opener => swig_Type'First + 1);
         begin
            if        Last = 0
              or else not begins_with (swig_Type (Last + 1 .. swig_Type'Last), ".")
            then
               return "";
            end if;

            declare
               Parameters : constant String := all_of (swig_Type (swig_Type'First + 2 .. Last - 1));
               Result     : constant String := to_CPP (swig_Type (Last + 2 .. swig_Type'Last));
            begin
               return (if Parameters = "?" or else Result = "" then "" else Result & " (" & Parameters & ")");
            end;
         end;

      else
         declare
            Opener : constant Natural := Index (swig_Type, "<(");
            Last   : constant Natural := (if Opener = 0 then 0 else Closer (swig_Type, Opener));
         begin
            if Opener = 0
            then
               return (if Index (swig_Type, "(") = 0 then swig_Type else "");     -- As an array, or a pointer to a member.

            elsif Last = 0
            then
               return "";
            end if;

            declare
               List : constant String := all_of (swig_Type (Opener + 2 .. Last - 2));
            begin
               return (if List = "?" then "" else swig_Type (swig_Type'First .. Opener) & List & swig_Type (Last .. swig_Type'Last));
            end;
         end;
      end if;
   end to_CPP;



   -------------------
   --- Standard Library
   --

   type standard_Template is
      record
         Name   : unbounded_String;     -- In 'std'.
         Suffix : unbounded_String;     -- Of the name of an instance.
      end record;

   function "+" (Text : in String) return unbounded_String
                 renames to_unbounded_String;

   the_Templates : constant array (Positive range <>) of standard_Template     -- Those for which swig4ada has a library file.
     := [(+"complex",    +"Complex"),
         (+"deque",      +"Deque"),
         (+"function",   +"Function"),
         (+"list",       +"List"),
         (+"map",        +"Map"),
         (+"multimap",   +"Multimap"),
         (+"multiset",   +"Multiset"),
         (+"pair",       +"Pair"),
         (+"set",        +"Set"),
         (+"shared_ptr", +"shared"),
         (+"stack",      +"Stack"),
         (+"unique_ptr", +"owner"),
         (+"vector",     +"Vector")];


   function Suffix_of (Template : in String) return String
   --
   -- It is "" when swig4ada has no file for the template.
   --
   is
   begin
      for Each of the_Templates
      loop
         if Template = "std::" & to_String (Each.Name)
         then
            return to_String (Each.Suffix);
         end if;
      end loop;

      return "";
   end Suffix_of;



   function File_of (Name : in String) return String
   --
   -- That of swig4ada's library which declares a type of the standard library which is no
   -- template, or is "" for any other name.
   --
   is (if    Name in "std::string"
                   | "std::wstring"
                   | "std::string_view"             then "std_" & last_Name (Name) & ".i"
       elsif Name in "std::u16string"
                   | "std::u32string"               then "std_u16string.i"
       elsif Name in "std::ios"       | "std::wios"
                   | "std::streambuf" | "std::wstreambuf"
                   | "std::istream"   | "std::wistream"
                   | "std::ostream"   | "std::wostream"
                   | "std::iostream"  | "std::wiostream" then "std_iostream.i"
       else                                              "");



   function standard_Name (Template : in String;   Argument : in String) return String
   --
   -- 'std::ostream' for an instance of 'std::basic_ostream' for a char, or "" when the instance
   -- has no such name.
   --
   is
      Start : constant String := "std::basic_";
   begin
      if not begins_with (Template, Start)
      then
         return "";
      end if;

      declare
         Name   : String          renames Template (Template'First + Start'Length .. Template'Last);
         Result : constant String :=      (if    Argument = "char"     then "std::"    & Name
                                           elsif Argument = "wchar_t"  then "std::w"   & Name
                                           elsif Argument = "char16_t" then "std::u16" & Name
                                           elsif Argument = "char32_t" then "std::u32" & Name
                                           else                             "");
      begin
         return (if File_of (Result) = "" then "" else Result);
      end;
   end standard_Name;



   function without_Defaults (Template : in String;   List : in Filenames.Vector) return Filenames.Vector
   --
   -- The arguments but for those which are what the standard library gives when there are none.
   --
   is
      Defaults : constant Filenames.Vector := ["std::allocator<", "std::less<", "std::default_delete<", "std::char_traits<"];
      Result   :          Filenames.Vector := List;
   begin
      if begins_with (Template, "std::")
      then
         while         Natural (Result.Length) > 1
              and then (for some Each of Defaults => begins_with (Result.last_Element, Each))
         loop
            Result.delete_last;
         end loop;
      end if;

      return Result;
   end without_Defaults;



   -----------
   --- Reading
   --

   type Reading is
      record
         is_Valid       : Boolean := False;     -- Swig4ada and the compiler can be expected to take the type.
         is_Endless     : Boolean := False;     -- It is not valid, as the typedefs of it go round in a ring.
         is_Uncopyable  : Boolean := False;

         Text           : unbounded_String;     -- As in an Item.
         Key            : unbounded_String;
         Name           : unbounded_String;
         long_Name      : unbounded_String;
         Files          : Filenames.Vector;
         Headers        : Filenames.Vector;

         Instances      : Vector;               -- Those which it needs, its own last.
         Iterator       : unbounded_String;     -- The type of that of a container, or empty.
         const_Iterator : unbounded_String;
      end record;


   package Reading_Vectors is new ada.Containers.Vectors (Positive, Reading);


   max_Depth : constant := 8;     -- Of typedefs of typedefs, and the like.


   function to_Identifier (Text : in String) return String
   --
   -- As Ada allows a name.
   --
   is
      Result : unbounded_String := +(if Text /= "" and then Text (Text'First) in '0' .. '9' then "n" else "");
   begin
      for Each of Text
      loop
         if Each /= '_'
         then
            append (Result, Each);

         elsif         Result /= ""
              and then Element (Result, Length (Result)) /= '_'
         then
            append (Result, '_');
         end if;
      end loop;

      return trim (to_String (Result), Left  => ada.Strings.maps.Null_Set,
                                       Right => ada.Strings.maps.to_Set ('_'));
   end to_Identifier;



   function Joined (Left, Right : in unbounded_String) return unbounded_String
   is (if    Left  = "" then Right
       elsif Right = "" then Left
       else                  Left & "_" & Right);


   procedure take (From : in Reading;   Into : in out Reading)
   --
   -- What a type needs, the type which is made of it needs also.
   --
   is
   begin
      for Each of From.Files
      loop
         add (Each, To => Into.Files);
      end loop;

      for Each of From.Headers
      loop
         add (Each, To => Into.Headers);
      end loop;

      for Each of From.Instances
      loop
         if (for all Other of Into.Instances => Other.Key /= Each.Key)
         then
            Into.Instances.append (Each);
         end if;
      end loop;
   end take;



   function Item_of (From : in Reading) return Item
   is (Text       => From.Text,
       Key        => From.Key,
       Name       => +to_Identifier (to_String (From.Name)),
       long_Name  => +to_Identifier (to_String (From.long_Name)),
       is_Typedef => False,
       Files      => From.Files,
       Headers    => From.Headers);


   basic_Names : constant Header.Name_Set := ["bool",      "char",      "char16_t",  "char32_t",  "double",    "float",
                                              "int",       "long",      "short",     "signed",    "size_t",    "unsigned",
                                              "void",      "wchar_t",   "ptrdiff_t", "intptr_t",  "uintptr_t",
                                              "int8_t",    "int16_t",   "int32_t",   "int64_t",
                                              "uint8_t",   "uint16_t",  "uint32_t",  "uint64_t"];


   function Words_of (Text : in String) return Filenames.Vector
   is
      Result : Filenames.Vector;
      First  : Positive := Text'First;
   begin
      for Each in Text'Range
      loop
         if Text (Each) = ' '
         then
            First := Each + 1;

         elsif        Each = Text'Last
              or else Text (Each + 1) = ' '
         then
            Result.append (Text (First .. Each));
         end if;
      end loop;

      return Result;
   end Words_of;



   function read (Text : in String;   Scope    : in String;
                                      Within   : in Table;
                                      by_Value : in Boolean;
                                      Depth    : in Natural := 0) return Reading;
   --
   -- What the type is. An object of it is needed when it is 'by_Value', so it must then be
   -- defined. The Depth is that of the typedefs, which may go round in a ring.


   function read_Pointer (Core : in String;   Suffix   : in String;
                                              is_Const : in Boolean;
                                              Scope    : in String;
                                              Within   : in Table;
                                              by_Value : in Boolean;
                                              Depth    : in Natural) return Reading
   --
   -- The Suffix is of the '*', '&' and 'const' which follow the Core.
   --
   is
      Result  : Reading         := read (Core, Scope, Within, by_Value => by_Value and then Suffix = "", Depth => Depth);
      Mark    : constant String := (if is_Const then "const " else "");
      Word    : constant String := (if is_Const then "const_" else "");
      Pointer : constant String := (if Index (Suffix, "*") = 0 then "" else "_Pointer");
   begin
      if not Result.is_Valid
      then
         return Result;
      end if;

      Result.Text           := Mark & Result.Text      & Suffix;
      Result.Key            := Mark & Result.Key       & Suffix;
      Result.Name           := Word & Result.Name      & Pointer;
      Result.long_Name      := Word & Result.long_Name & Pointer;
      Result.Iterator       := null_unbounded_String;
      Result.const_Iterator := null_unbounded_String;
      Result.is_Uncopyable  := Result.is_Uncopyable and then Suffix = "";

      return Result;
   end read_Pointer;



   function read_Function (Text : in String;   Opener : in Positive;
                                               Scope  : in String;
                                               Within : in Table;
                                               Depth  : in Natural) return Reading
   --
   -- As: 'void (int, foo::Bar*)'.
   --
   is
      the_Result : constant Reading := read (trimmed (Text (Text'First .. Opener - 1)), Scope, Within, by_Value => True, Depth => Depth);
      Result     :          Reading;
   begin
      if not the_Result.is_Valid
      then
         return (is_Endless => the_Result.is_Endless, others => <>);
      end if;

      for Each of Arguments (Text (Opener + 1 .. Text'Last - 1))
      loop
         declare
            Parameter : constant Reading := read (Each, Scope, Within, by_Value => True, Depth => Depth);
         begin
            if not Parameter.is_Valid
            then
               return (is_Endless => Parameter.is_Endless, others => <>);
            end if;

            append (Result.Text, (if Result.Text = "" then "" else ", ") & Parameter.Text);
            append (Result.Key,  (if Result.Key  = "" then "" else ", ") & Parameter.Key);
            Result.Name      := Joined (Result.Name,      Parameter.Name);
            Result.long_Name := Joined (Result.long_Name, Parameter.long_Name);
            take (Parameter, Into => Result);
         end;
      end loop;

      Result.is_Valid := True;
      Result.Text     := the_Result.Text & " (" & Result.Text & ")";
      Result.Key      := the_Result.Key  & " (" & Result.Key  & ")";

      if the_Result.Name /= "void"
      then
         Result.Name      := Joined (Result.Name,      "to_" & the_Result.Name);
         Result.long_Name := Joined (Result.long_Name, "to_" & the_Result.long_Name);
      end if;

      take (the_Result, Into => Result);

      return Result;
   end read_Function;



   function Iterator_of (Container : in Reading;   Name : in String) return Reading
   --
   -- The Name is that of the type within the container.
   --
   is
      is_Const : constant Boolean := ends_with (Name, "const_iterator");
      Result   :          Reading := Container;
   begin
      Result.Text           := (if is_Const then Container.const_Iterator else Container.Iterator);

      if        Result.Text = ""
        or else Name not in "iterator" | "const_iterator"
      then
         return (others => <>);
      end if;

      Result.is_Uncopyable  := False;
      Result.Key            := Result.Text;
      Result.Name           := Container.Name      & (if is_Const then "_const_Iterator" else "_Iterator");
      Result.long_Name      := Container.long_Name & (if is_Const then "_const_Iterator" else "_Iterator");
      Result.Iterator       := null_unbounded_String;
      Result.const_Iterator := null_unbounded_String;
      Result.Instances.append (Item_of (Result));

      return Result;
   end Iterator_of;



   function read_Template (Text : in String;   Opener : in Positive;
                                               Scope  : in String;
                                               Within : in Table;
                                               Depth  : in Natural) return Reading
   --
   -- As: 'foo::Bar<int>'.
   --
   is
      Last      : constant Natural          := Closer (Text, Opener);
      Name      : constant String           := trimmed (Text (Text'First .. Opener - 1));
      own_Name  : constant String           := (if begins_with (Name, "std::") then "" else full_Name (Name, Scope, Within));
      Template  : constant String           := (if    own_Name /= ""              then Spelling (own_Name, Within)
                                                elsif begins_with (Name, "std::") then Name
                                                else                                   "std::" & Name);     -- As 'using namespace std' allows.
      Suffix    : constant String           := Suffix_of (Template);
      the_List  : constant Filenames.Vector := (if Last = 0
                                                then Filenames.Vector'[]     -- Qualified for GNAT 15.
                                                else without_Defaults (Template, Arguments (Text (Opener + 1 .. Last - 1))));
      the_Types :          Reading_Vectors.Vector;
      Result    :          Reading;


      function Instance_of (Template : in String;   Arguments : in unbounded_String) return unbounded_String
      is (Template & "<" & Arguments & (if Tail (Arguments, 1) = ">" then " >" else ">"));


      procedure add_Iterators
      is
         Element : unbounded_String renames the_Types (1).Text;


         function Constant_of (the_Type : in unbounded_String) return unbounded_String
         is (if Tail (the_Type, 1) = "*" then the_Type & " const" else "const " & the_Type);

      begin
         if Template = "std::vector"
         then
            Result.Iterator       := Instance_of ("__gnu_cxx::__normal_iterator",              Element  & "*, " & Result.Text);
            Result.const_Iterator := Instance_of ("__gnu_cxx::__normal_iterator", Constant_of (Element) & "*, " & Result.Text);

         elsif Template = "std::map"
         then
            declare
               the_Pair : constant unbounded_String := Instance_of ("std::pair", Constant_of (Element) & ", " & the_Types (2).Text);
            begin
               Result.Iterator       := Instance_of ("std::_Rb_tree_iterator",       the_Pair);
               Result.const_Iterator := Instance_of ("std::_Rb_tree_const_iterator", the_Pair);
            end;
         end if;
      end add_Iterators;

   begin
      if the_List.is_Empty
      then
         return Result;

      elsif standard_Name (Template, the_List (1)) /= ""
      then
         return (if Natural (the_List.Length) = 1 and then Last = Text'Last
                 then read (standard_Name (Template, the_List (1)), "", Within, by_Value => False)
                 else Result);

      elsif own_Name /= ""
      then
         if        not Within.Types (own_Name).Declared.is_Template
           or else not Within.Types (own_Name).Declared.is_Defined
           or else     Within.Types (own_Name).Declared.is_in_Class
           or else     Within.Types (own_Name).Declared.Alias /= ""
           or else Template = ""
         then
            return Result;
         end if;

         add (to_String (Within.Types (own_Name).Filename), To => Result.Headers);

      elsif Suffix = ""
      then
         return Result;

      else
         add ("std_" & last_Name (Template) & ".i", To => Result.Files);
      end if;

      for Each of the_List
      loop
         the_Types.append (read (Each, Scope, Within, by_Value => True, Depth => Depth));

         declare
            the_Type : Reading renames the_Types (the_Types.last_Index);
         begin
            if        not the_Type.is_Valid
              or else (         the_Type.is_Uncopyable
                       and then own_Name  = ""
                       and then Template not in "std::shared_ptr" | "std::unique_ptr" | "std::function")     -- The others copy an element.
            then
               return (is_Endless => the_Type.is_Endless, others => <>);
            end if;

            append (Result.Text, (if Result.Text = "" then "" else ", ") & the_Type.Text);
            append (Result.Key,  (if Result.Key  = "" then "" else ", ") & the_Type.Key);
            Result.Name      := Joined (Result.Name,      the_Type.Name);
            Result.long_Name := Joined (Result.long_Name, the_Type.long_Name);
            take (the_Type, Into => Result);
         end;
      end loop;

      Result.is_Valid      := True;
      Result.is_Uncopyable := Template = "std::unique_ptr";
      Result.Text          := Instance_of (Template, Result.Text);
      Result.Key           := Instance_of (Template, Result.Key);
      Result.Name          := Joined (Result.Name,      +(if Suffix = "" then last_Name (Template) else Suffix));
      Result.long_Name     := Joined (Result.long_Name, +(if Suffix = "" then last_Name (Template) else Suffix));
      Result.Instances.append (Item_of (Result));
      add_Iterators;

      if Last = Text'Last
      then
         return Result;

      elsif begins_with (Text (Last + 1 .. Text'Last), "::")
      then
         return Iterator_of (Result, Text (Last + 3 .. Text'Last));

      else
         return (others => <>);
      end if;
   end read_Template;



   function is_Uncopyable (Name : in String;   Within : in Table;
                                               Depth  : in Natural := 0) return Boolean
   --
   -- Whether the class of the Name, in full, or a part of it has objects which can not be copied.
   --
   is
      the_Class : Declaration.Type_Name renames Within.Types (Name).Declared;


      function is_Fixed (Part : in String) return Boolean
      is
         Found : constant String := full_Name (Part, to_String (the_Class.Name) & "::", Within);
      begin
         return        Index (Part, "unique_ptr<")  /= 0
               or else Index (Part, "std::atomic<") /= 0
               or else Index (Part, "mutex")        /= 0
               or else Part in "std::thread" | "std::condition_variable" | "std::once_flag"
               or else (        Found /= ""
                        and then Found /= Name
                        and then Depth  < max_Depth
                        and then is_Uncopyable (Found, Within, Depth + 1));
      end is_Fixed;

   begin
      return        the_Class.is_Uncopyable
            or else (for some Each of the_Class.Parts => is_Fixed (Each));
   end is_Uncopyable;



   function read_Name (Name : in String;   Scope    : in String;
                                           Within   : in Table;
                                           by_Value : in Boolean;
                                           Depth    : in Natural) return Reading
   is
      Found    : constant String := full_Name (Name, Scope, Within);
      std_Name : constant String := (if    File_of (Name)           /= "" then Name
                                     elsif Found                    /= "" then ""
                                     elsif File_of ("std::" & Name) /= "" then "std::" & Name     -- As 'using namespace std' allows.
                                     else                                      "");
      Result   :          Reading;
   begin
      if std_Name /= ""
      then
         Result.is_Valid  := True;
         Result.Text      := +std_Name;
         Result.Key       := +std_Name;
         Result.Name      := +last_Name (std_Name);
         Result.long_Name := Result.Name;
         Result.Files     := [File_of (std_Name)];

         return Result;

      elsif Found = ""
      then
         if last_Name (Name) in "iterator" | "const_iterator"
         then
            declare
               Outer     : constant String  := Scope_of (Name);
               Container : constant Reading := (if Outer'Length < 3
                                                then Result
                                                else read (Outer (Outer'First .. Outer'Last - 2), Scope, Within, by_Value, Depth + 1));
            begin
               return (if Container.is_Valid then Iterator_of (Container, last_Name (Name)) else Result);
            end;
         end if;

         return Result;

      elsif        Within.Types (Found).Declared.is_Template
           or else Spelling (Found, Within) = ""
      then
         return Result;
      end if;

      declare
         the_Type    : Known_Type renames Within.Types (Found);
         is_Instance : Boolean    :=      False;


         function is_Unique (Name : in String) return Boolean     -- No type of another namespace has the Name.
         is (if Within.Types.contains (Name)
             then not Within.short_Names.contains (Name)
             else     Within.short_Names          (Name) /= "");

      begin
         if the_Type.Declared.Alias /= ""
         then
            Result := read (to_String (the_Type.Declared.Alias),
                            Scope    => to_String (the_Type.Declared.Scope),
                            Within   => Within,
                            by_Value => by_Value,
                            Depth    => Depth + 1);

            if         Result.is_Valid
              and then File_of (to_String (Result.Text)) /= ""     -- So the instance can go ahead of the header of the typedef.
            then
               return Result;

            elsif not Result.is_Valid
            then
               if        Result.is_Endless
                 or else Index (the_Type.Declared.Alias, "<") = 0
               then
                  return Result;
               end if;

               Result.Key := +Found;     -- As 'Json::String' is of an allocator which can not be worked out.
            end if;

            is_Instance :=         not Result.Instances.is_Empty
                          and then Result.Instances.last_Element.Key = Result.Key;

         elsif         by_Value
              and then not the_Type.Declared.is_Defined
         then
            return Result;

         else
            Result.Key           := +Found;
            Result.is_Uncopyable := by_Value and then is_Uncopyable (Found, Within);
         end if;

         Result.is_Valid  := True;
         Result.Text      := +Spelling (Found, Within);
         Result.Name      := +last_Name (Found);
         Result.long_Name := (if the_Type.Declared.is_in_Class
                              then Joined (+last_Name (Slice (the_Type.Declared.Scope, 1, Length (the_Type.Declared.Scope) - 2)), Result.Name)
                              else Result.Name);
         add (to_String (the_Type.Filename), To => Result.Headers);

         if         is_Instance
           and then not the_Type.Declared.is_in_Class
           and then is_Unique (last_Name (Found))
         then
            Result.Instances (Result.Instances.last_Index).Name       := +to_Identifier (to_String (Result.Name));
            Result.Instances (Result.Instances.last_Index).is_Typedef := True;
         end if;

         return Result;
      end;
   end read_Name;



   function read (Text : in String;   Scope    : in String;
                                      Within   : in Table;
                                      by_Value : in Boolean;
                                      Depth    : in Natural := 0) return Reading
   is
      Result : Reading;


      function has_Prefix (Word : in String) return Boolean
      is (begins_with (Text, Word & " "));

      function without (Word : in String) return String
      is (trimmed (Text (Text'First + Word'Length .. Text'Last)));

   begin
      if        Text = ""
        or else Depth > max_Depth
      then
         return (is_Endless => Text /= "", others => <>);
      end if;

      for Each of Filenames.Vector' (["typename", "struct", "class", "union", "enum"])
      loop
         if has_Prefix (Each)
         then
            return read (without (Each), Scope, Within, by_Value, Depth);
         end if;
      end loop;

      -- The marks which follow it, such as those of 'foo* const&'.
      --
      declare
         Last   : Natural          := Text'Last;
         Suffix : unbounded_String;
         Mark   : unbounded_String;
      begin
         loop
            Mark := +(if    Text (Last) in '*' | '&'                        then [Text (Last)]
                      elsif ends_with (Text (Text'First .. Last), " const")
                        or else ends_with (Text (Text'First .. Last), "*const") then " const"
                      else                                                       "");
            exit when Mark = "";

            Last   := Last - trimmed (to_String (Mark))'Length;
            Suffix := Mark & Suffix;

            while         Last > Text'First
                 and then Text (Last) = ' '
            loop
               Last := Last - 1;
            end loop;

            if Last <= Text'First and then Text (Text'First) in '*' | '&'
            then
               return Result;
            end if;
         end loop;

         if        Suffix /= ""
           or else has_Prefix ("const")
         then
            declare
               is_Const : constant Boolean := has_Prefix ("const") or else Index (Suffix, " const") = 1;     -- 'char const*' is 'const char*'.
               Core     : constant String  := trimmed (Text ((if has_Prefix ("const") then Text'First + 6 else Text'First) .. Last));
               Marks    : constant String  := to_String (Suffix);
            begin
               return read_Pointer (Core, (if begins_with (Marks, " const") then Marks (7 .. Marks'Last) else Marks),
                                    is_Const, Scope, Within, by_Value, Depth);
            end;
         end if;
      end;

      if (for all Each of Words_of (Text) => basic_Names.contains (Each))
      then
         Result.is_Valid  := True;
         Result.Text      := +Text;
         Result.Key       := +(if Text = "unsigned" then "unsigned int" else Text);
         Result.Name      := +translate (Text, ada.Strings.maps.to_Mapping (" ", "_"));
         Result.long_Name := Result.Name;

         return Result;

      elsif (for all Each of Text => Each in '0' .. '9')     -- An argument which is no type.
      then
         Result.is_Valid  := True;
         Result.Text      := +Text;
         Result.Key       := +Text;
         Result.Name      := +Text;
         Result.long_Name := +Text;

         return Result;
      end if;

      if Text (Text'Last) = ')'
      then
         for Each in Text'Range
         loop
            if Text (Each) in '(' | '<'
            then
               if Closer (Text, Opener => Each) = Text'Last
               then
                  return (if Each = Text'First then Result else read_Function (Text, Each, Scope, Within, Depth));
               end if;
            end if;
         end loop;

         return Result;
      end if;

      declare
         Opener : constant Natural := Index (Text, "<");
      begin
         if Opener > Text'First
         then
            return read_Template (Text, Opener, Scope, Within, Depth);

         elsif (for all Each of Text => Header.is_Word (Each) or else Each = ':')
         then
            return read_Name (Text, Scope, Within, by_Value, Depth);

         else
            return Result;
         end if;
      end;
   end read;



   ------------
   --- Instance
   --

   function to_Instances (Text : in String;   Scope  : in String;
                                              Within : in Table) return Vector
   is
      Result : constant Reading := read (trimmed (Text), Scope, Within, by_Value => False);
   begin
      if        not Result.is_Valid
        or else is_in_Template (Scope, Within)
      then
         return [];

      elsif not Result.Instances.is_Empty
      then
         return Result.Instances;

      elsif         not Result.Files.is_Empty
           and then Index (Text, "<") /= 0     -- As 'std::basic_string<wchar_t>'.
      then
         return [(Key => Result.Key, Files => Result.Files, others => <>)];

      else
         return [];
      end if;
   end to_Instances;



   function standard_String (Text : in String;   Scope  : in String;
                                                 Within : in Table) return String
   is
      Name : constant String := full_Name (Text, Scope, Within);


      function is_Choice (Allocator : in String;   Scope : in String) return Boolean
      --
      -- Whether the allocator is a template which is made of 'std::allocator' and another one.
      --
      is
         Opener : constant Natural := Index (Allocator, "<");
         Name   : constant String  := (if Opener = 0 then "" else full_Name (Allocator (Allocator'First .. Opener - 1), Scope, Within));
      begin
         return         Name /= ""
               and then Index (Within.Types (Name).Declared.Alias, "std::allocator<") /= 0;
      end is_Choice;

   begin
      if        Name = ""
        or else Within.Types (Name).Declared.is_in_Class
        or else Within.Types (Name).Declared.is_Template
      then
         return "";
      end if;

      declare
         the_Type : Declaration.Type_Name renames Within.Types (Name).Declared;
         Alias    : constant String       :=      to_String (the_Type.Alias);
         Start    : constant String       :=      "std::basic_string<";
         List     : constant Filenames.Vector := (if begins_with (Alias, Start) and then Alias (Alias'Last) = '>'
                                                  then Arguments (Alias (Alias'First + Start'Length .. Alias'Last - 1))
                                                  else Filenames.Vector'[]);     -- Qualified for GNAT 15.
      begin
         return (if         Natural (List.Length) = 3
                   and then List (1) = "char"
                   and then is_Choice (List (3), to_String (the_Type.Scope))
                 then Name
                 else "");
      end;
   end standard_String;


end swig4ada_GUI.Template;
