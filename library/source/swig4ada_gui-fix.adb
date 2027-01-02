with
     swig4ada_GUI.Compiler,
     swig4ada_GUI.Exports,
     swig4ada_GUI.Message,
     swig4ada_GUI.Module,
     swig4ada_GUI.pkg_Config,
     swig4ada_GUI.text_File,

     GNAT.OS_Lib,

     ada.Characters.handling,
     ada.Characters.latin_1,
     ada.Directories,
     ada.IO_Exceptions,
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

   package Place_Vectors is new ada.Containers.Vectors (Positive, Positive);


   function begins_with (Text : in String;   Start : in String) return Boolean
   is (        Text'Length                >= Start'Length
       and then Head (Text, Start'Length)  = Start);

   function ends_with   (Text : in String;   Ending : in String) return Boolean
   is (        Text'Length                 >= Ending'Length
       and then Tail (Text, Ending'Length)  = Ending);


   function last_Name (Name : in String) return String
   --
   -- 'Bar' for 'foo::Bar'.
   --
   is
      Colons : constant Natural := Index (Name, "::", Going => ada.Strings.Backward);
   begin
      return (if Colons = 0 then Name else Name (Colons + 2 .. Name'Last));
   end last_Name;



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
      Underlying : constant String  := "as its underlying type ('";     -- That of an enumeration.
      Start      : constant Natural := Index (Message, Underlying);
   begin
      if Index (Message, " is not defined ") /= 0     -- The type is known, but not its size.
      then
         return "";

      elsif Start /= 0
      then
         declare
            First : constant Positive := Start + Underlying'Length;
            Last  : constant Integer  := Index (Message, "')", From => First) - 1;
         begin
            return (if Last >= First then plain_Name (Message (First .. Last)) else "");
         end;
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



   function undefined_Type (Message : in String) return String
   --
   -- The type which the Message, swig4ada's warning 865 (since 1a4cd6f9), tells that nothing
   -- which it is shown defines, so that it takes it for a handle, as the interface file alone
   -- declares it: 'u_int32_t' of "db.h:131: Warning 865: The type 'u_int32_t' is defined by
   -- nothing which the tool is shown. It is read as an address in 'db_c.a_a_db.pgsize', ...".
   -- Else "".
   --
   is
      Marker : constant String  := ": Warning 865: The type '";
      Found  : constant Natural := Index (Message, Marker);
      Ending : constant Natural := (if Found = 0 then 0 else Index (Message, "'", From => Found + Marker'Length));
   begin
      return (if Ending = 0 then "" else Message (Found + Marker'Length .. Ending - 1));
   end undefined_Type;



   function Handle_of (Message : in String) return String
   --
   -- The type which swig4ada took for a handle that the Message is of, as a check of the
   -- wrapper finds it is none, or as swig4ada warns of it, else "".
   --
   is
      Checked : constant String := Compiler.handle_Type (Message);
   begin
      return (if Checked /= "" then Checked else undefined_Type (Message));
   end Handle_of;



   -----------
   --- Context
   --

   function linked_Name (Symbol : in String) return String;     -- Ahead of its body, which is among those of the fixes.



   function user_Name (Referrer : in String) return String
   --
   -- That by which an '%ignore' leaves out the function which the linker tells refers to what
   -- the libraries lack, as it names it (Compiler.referring_Function): an inline function of a
   -- header, whose code the wrapper has, as upb's 'upb_gmalloc'; else "", as of the wrapper's
   -- own ('Ada_f', 'SwigValueWrapper<T>::operator=', and what swig4ada's library puts in it,
   -- which it names 'swig_ada_<name>' or 'SwigAda<Name>', as since 1e2b3eed the
   -- 'SwigAdaValueWrapper<T>::drop' of a class whose own 'operator new' or 'operator delete' the
   -- wrapper may not use), of namespace std, or of a destructor, which is bound with its class.
   --
   is
      Name : constant String := linked_Name (Referrer);
   begin
      if        Name = ""
        or else begins_with (Name, "SWIG_")
        or else begins_with (Name, "swig_")
        or else begins_with (Name, "SwigValueWrapper<")
        or else begins_with (Name, "SwigAda")
        or else begins_with (Name, "std::")
        or else begins_with (Name, "__gnu_cxx::")
        or else Index (Name, "~") /= 0
      then
         return "";
      end if;

      return Name;
   end user_Name;



   function is_Word_Part (Each : in Character) return Boolean
   is (Each in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_');



   function type_Name (Message : in String) return String
   --
   -- That which the Message, of a compiler, tells is the name of a type which it does not know:
   -- gcc's "unknown type name 'T'" and g++'s "'T' does not name a type", else "".
   --
   is
      Unknown : constant Natural := Index (Message, ": error: unknown type name '");
      Error   : constant Natural := Index (Message, ": error: '");
   begin
      if Unknown /= 0
      then
         declare
            First : constant Positive := Unknown + 28;
            Last  : constant Natural  := Index (Message, "'", From => First);
         begin
            return (if Last = 0 then "" else Message (First .. Last - 1));
         end;

      elsif Error /= 0
      then
         declare
            First : constant Positive := Error + 10;
            Last  : constant Natural  := Index (Message, "'", From => First);
         begin
            if         Last /= 0
              and then Index (Message, "' does not name a type", From => Last) = Last
            then
               return Message (First .. Last - 1);
            end if;
         end;
      end if;

      return "";
   end type_Name;



   function Place_of (Message : in String) return String
   --
   -- That of a message of a compiler which it begins with, as 'foo_wrap.c:12:28', else "".
   --
   is
      Error : constant Natural := Index (Message, ": error: ");
   begin
      return (if Error = 0 then "" else Message (Message'First .. Error - 1));
   end Place_of;



   procedure read_Messages (Messages : in String;   Context : in out Fix.Context)
   is
      First       : Positive := Messages'First;
      Last        : Natural;

      Used        : Filenames.Vector;     -- The names which the compiler does not see declared, where the wrapper uses each,
      Unused      : Header.Name_Set;      -- where it does not, at any place which the compiler tells of,
      Types       : Header.Name_Set;      -- and those which it tells are of types.

      the_Wrapper : unbounded_String;     -- The name of the file which the compiler told of last, as it is in the messages,
      Text        : unbounded_String;     -- its text,
      Starts      : Place_Vectors.Vector; -- and where each of its lines begins.

      the_User    : unbounded_String;     -- That by which an '%ignore' leaves out the function which the linker told the references after are in.
      in_Header   : unbounded_String;     -- The line before, where it tells that a name is not declared at a line of a header.


      function Line_of (Message : in String) return String
      --
      -- That of the wrapper at which the Message, of its compiler, is, else "", as where it is
      -- not to be read.
      --
      is
         the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Message);
         Name      : constant String                     := to_String (the_Place.Filename);
      begin
         if Name /= to_String (the_Wrapper)
         then
            declare
               Filename : constant String := absolute (Name, to_String (Context.Folder));
            begin
               the_Wrapper := to_unbounded_String (Name);
               Text        := to_unbounded_String (if is_Readable (Filename) then text_File.load (Filename) else "");
               Starts.clear;
               Starts.append (1);

               declare
                  End_of_Line : Natural := Index (Text, [1 => LF]);
               begin
                  while End_of_Line /= 0
                  loop
                     Starts.append (End_of_Line + 1);
                     End_of_Line := Index (Text, [1 => LF], From => End_of_Line + 1);
                  end loop;
               end;
            end;
         end if;

         if        the_Place.Line = 0
           or else the_Place.Line > Natural (Starts.Length)
         then
            return "";
         end if;

         declare
            First : constant Positive := Starts (the_Place.Line);
            Last  : constant Natural  := (if the_Place.Line = Natural (Starts.Length) then Length (Text)
                                                                                      else Starts (the_Place.Line + 1) - 2);
         begin
            return Slice (Text, First, Last);
         end;
      end Line_of;


      function Column_of (Message : in String) return Natural
      --
      -- That of 'foo_wrap.c:12:28: error: ...', else zero.
      --
      is
         Error : constant Natural := Index (Message, ": error: ");
         Colon : constant Natural := (if Error = 0 then 0 else Index (Message (Message'First .. Error - 1), ":", Going => ada.Strings.Backward));
      begin
         if        Colon = 0
           or else Colon = Error - 1
           or else (for some Each of Message (Colon + 1 .. Error - 1) => Each not in '0' .. '9')
         then
            return 0;
         end if;

         return Natural'Value (Message (Colon + 1 .. Error - 1));
      end Column_of;


      function is_Used (Message : in String;   Name : in String) return Boolean
      --
      -- Whether the Message of the compiler of the wrapper tells of the Name where the wrapper
      -- uses what a header declares, which is what the compiler does not see: where the wrapper
      -- calls it, or reads it as the value of a literal ('ada_literal_E = (int) (E);'), or the
      -- member of a class. Not where it is a type, nor a name of the wrapper's own, which a
      -- declaration declares with a type that the compiler does not know: g++ then reads the
      -- declaration as an expression, and tells that each name in it is not declared, as of
      -- ICU's 'UnicodeString *arg1 = 0 ;', where swig4ada does not know the namespace which a
      -- macro opens; and gcc tells that a type which it does not know is undeclared where it is
      -- that of a cast, as of mbedtls's '(mbedtls_ecp_keypair *)', which x25519.h uses without
      -- including its header.
      --
      is
         Part   : constant String  := last_Name (Name);
         Line   : constant String  := Line_of   (Message);
         Column : constant Natural := Column_of (Message);
         Start  : Natural          := 0;     -- That of the place of the Part in the Line which is nearest the Column.
         Next   : Natural;
      begin
         if        Index (Message, ": error: implicit declaration of function '") /= 0     -- As gcc tells that it is a call,
           or else Index (Message, " has no member named '")                      /= 0     -- or of a member.
         then
            return True;
         end if;

         if Line = "" or else Part = ""
         then
            return False;
         end if;

         Next := Index (Line, Part);

         while Next /= 0
         loop
            if         (Next = Line'First                or else not is_Word_Part (Line (Next - 1)))
              and then (Next + Part'Length > Line'Last   or else not is_Word_Part (Line (Next + Part'Length)))
              and then (Start = 0 or else abs (Next - Line'First + 1 - Column) < abs (Start - Line'First + 1 - Column))
            then
               Start := Next;
            end if;

            Next := Index (Line, Part, From => Next + 1);
         end loop;

         if Start = 0
         then
            return False;
         end if;

         declare
            After  : constant Natural := Index_non_Blank (Line (Start + Part'Length .. Line'Last));
            Before : Natural          := Start - 1;     -- Of what is ahead of the Name and its scopes.
         begin
            while Before >= Line'First
              and then (is_Word_Part (Line (Before)) or else Line (Before) = ':')
            loop
               Before := Before - 1;
            end loop;

            Before := (if Before < Line'First then 0 else Index_non_Blank (Line (Line'First .. Before), Going => ada.Strings.Backward));

            if After = 0
            then
               return False;

            elsif Line (After) = '('     -- A call, but not the construction of a type: 'new T (...)'.
            then
               return not (        Before >= Line'First + 2
                           and then Line (Before - 2 .. Before) = "new"
                           and then (Before - 3 < Line'First or else not is_Word_Part (Line (Before - 3))));

            elsif     Line (After) /= ')'
              or else After = Line'Last
            then
               return False;

            else     -- The value which ends the declaration of the literal, as '(int) (E);'.
               declare
                  Ending : constant Natural := Index_non_Blank (Line (After + 1 .. Line'Last));
               begin
                  return     Ending /= 0
                    and then Line (Ending) = ';'
                    and then Index (Line, "ada_literal_") /= 0;
               end;
            end if;
         end;
      end is_Used;


      function name_At (Message : in String;   Name : in String) return String
      --
      -- The name which the wrapper has at the place where the Message of its compiler tells that
      -- the Name is not declared, where the wrapper's line does not have the Name, else "": it
      -- may be a macro of a header whose expansion uses the Name, which to_Context takes, as gcc
      -- tells of an error within a macro of a header of the system where the wrapper expands it,
      -- as of a call of a function which the macro is, or of a constant which it is. X11's
      -- Intrinsic.h declares XtIsOverrideShell, and then defines it as a macro which uses the
      -- overrideShellWidgetClass of Shell.h, which it does not include.
      --
      is
         Line   : constant String  := Line_of   (Message);
         Column : constant Natural := Column_of (Message);
         Start  : Natural;
         Last   : Natural;
      begin
         if        Line = ""
           or else Column = 0
           or else Column > Line'Length
         then
            return "";
         end if;

         Start := Index (Line, Name);

         while Start /= 0     -- Where it has the Name, it is not an expansion which uses it.
         loop
            if         (Start = Line'First                or else not is_Word_Part (Line (Start - 1)))
              and then (Start + Name'Length > Line'Last   or else not is_Word_Part (Line (Start + Name'Length)))
            then
               return "";
            end if;

            Start := Index (Line, Name, From => Start + 1);
         end loop;

         Start := Line'First + Column - 1;
         Last  := Start - 1;

         while Last < Line'Last
           and then is_Word_Part (Line (Last + 1))
         loop
            Last := Last + 1;
         end loop;

         return Line (Start .. Last);
      end name_At;


      function name_Within (Message : in String;   Scope : in String) return String
      --
      -- The name which the wrapper has within the Scope at the place where the Message of its
      -- compiler tells that the Scope is not declared, as g++ tells the column of its last part
      -- ('a2' of 'boost::tt_align_ns::a2'), else "". Where the wrapper uses it as a type, as a
      -- '*' or a '&' follows it, it is the whole name, with the scopes of its own, of a class
      -- in a namespace ('detail::terminal' of 'boost::multiprecision::detail::terminal') or a
      -- class within a class (boost hana's 'make_partial_t::secret'); else its first part, as
      -- of a member of a class ('null_mutex' of '&boost::asio::detail::null_mutex::lock'), but
      -- not an operator.
      --
      is
         Line   : constant String  := Line_of   (Message);
         Column : constant Natural := Column_of (Message);
         Place  : constant Integer := Line'First + Column - 1;
         Start  : Natural          := Index (Line, Scope & "::");
         Last   : Natural;
      begin
         while Start /= 0
         loop
            if         Start <= Place
              and then Place <  Start + Scope'Length
              and then (Start = Line'First or else not is_Word_Part (Line (Start - 1)))
            then
               declare
                  First : constant Positive := Start + Scope'Length + 2;
                  Part  :          Natural  := 0;     -- The end of the first part.
                  After :          Natural;
               begin
                  Last := First - 1;     -- At its second ':'.

                  loop
                     while Last < Line'Last
                       and then is_Word_Part (Line (Last + 1))
                     loop
                        Last := Last + 1;
                     end loop;

                     if Part = 0
                     then
                        Part := Last;
                     end if;

                     exit when    Last + 3 > Line'Last
                          or else Line (Last + 1 .. Last + 2) /= "::"
                          or else not is_Word_Part (Line (Last + 3))
                          or else (Last + 10 <= Line'Last
                                   and then Line (Last + 3 .. Last + 10) = "operator");
                     Last := Last + 2;
                  end loop;

                  After := Last + 1;

                  while After <= Line'Last
                    and then Line (After) = ' '
                  loop
                     After := After + 1;
                  end loop;

                  if Line (First .. Part) = "operator"
                  then
                     return "";

                  elsif After <= Line'Last
                    and then Line (After) in '*' | '&'
                  then
                     return Line (First .. Last);

                  else
                     return Line (First .. Part);
                  end if;
               end;
            end if;

            Start := Index (Line, Scope & "::", From => Start + 1);
         end loop;

         return "";
      end name_Within;


      function held_Member (Message : in String;   the_Use : in String) return String
      --
      -- The member of a class, as an '%ignore' names it, which the Use, as a check of a handle of
      -- the Message names it, is: 'grpc_core::BasicMemoryQuota::AllocatorBucket::Shard::shard_mu'
      -- of 'httpcli_c.Shard.shard_mu', by the function of the wrapper which gives its address,
      -- "extern void * ada_member_httpcli_c_Shard_shard_mu
      -- (grpc_core::BasicMemoryQuota::AllocatorBucket::Shard * object)", whose body has
      -- '&object->shard_mu'. Else "", as of a variable, or of a member which the record of its
      -- class lays out, which has no such function.
      --
      -- SWIG knows a member of a structure which only a typedef names, which has no tag, by the
      -- member's name alone, as it names the structure after its members ('typedef union { ... }
      -- zend_random_bytes_insecure_state;'), and that of one which has a tag by the tag. In C the
      -- wrapper names the structure of a typedef by the typedef, tag or none ('named_t * object'
      -- of 'typedef struct _named { ... } named_t;', where 'union tagged' is 'union tagged *
      -- object'), so there it is the name alone ('align').
      --
      is
         Line   : constant String  := Line_of (Message);     -- To read the wrapper which it is of.
         pragma Unreferenced (Line);

         Getter : constant String  := "ada_member_" & Translate (the_Use, ada.Strings.maps.to_Mapping (".", "_")) & " (";
         Found  : constant Natural := Index (Text, Getter);
         Ending : Natural;
         Member : Natural;
         Last   : Natural;
      begin
         if Found = 0
         then
            return "";
         end if;

         Ending := Index (Text, " * object)", From => Found);
         Member := (if Ending = 0 then 0 else Index (Text, "object->", From => Ending + 1));

         if        Ending = 0
           or else Member = 0
           or else Index (Slice (Text, Found, Ending), [1 => LF]) /= 0     -- The parameter is on the line of the function's name,
           or else Member - Ending > 40                                      -- and the member in its first statement.
         then
            return "";
         end if;

         Member := Member + 8;
         Last   := Member - 1;

         while     Last < Length (Text)
           and then Element (Text, Last + 1) in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_'
         loop
            Last := Last + 1;
         end loop;

         declare
            Class : constant String := trim (Slice (Text, Found + Getter'Length, Ending - 1), Blanks, Blanks);
            Plain : constant String := (if    begins_with (Class, "struct ") then Class (Class'First + 7 .. Class'Last)
                                        elsif begins_with (Class, "union ")  then Class (Class'First + 6 .. Class'Last)
                                        elsif begins_with (Class, "class ")  then Class (Class'First + 6 .. Class'Last)
                                        else  Class);
            Name  : constant String := (if Last < Member then "" else Slice (Text, Member, Last));
         begin
            return (if    Name = ""                                                        then ""
                    elsif Plain = Class and then ends_with (to_String (the_Wrapper), ".c") then Name
                    else                                                                        Plain & "::" & Name);
         end;
      end held_Member;

   begin
      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);

         if Last = 0
         then
            Last := Messages'Last + 1;
         end if;

         declare
            Line   : String renames Messages (First .. Last - 1);
            Name   : constant String := unknown_Type (Line);
            File   : constant String := (if Name = "FILE"     -- The messages do not tell of its library file.
                                         then "%include <file.i>"
                                         else Quoted (Line, "which is not known.", After => " declares it"));
            Symbol : constant String := Compiler.missing_Symbol (Line);
            Linked : constant String := (if Symbol = "" then "" else linked_Name (Symbol));
            Hidden : constant String := Compiler.undeclared_Name (Line);
            Scope  : constant String := Compiler.undeclared_Scope (Line);
            User   : constant String := Compiler.referring_Function (Line);
         begin
            -- gcc tells of a name which is not declared within the body of a macro of a header at
            -- the header's line, and then of the line of the wrapper which expands it, as the
            -- Expanding of the place of the first: php's main/php.h defines 'zendlex' as 'phplex',
            -- which nothing declares, and the wrapper's call of the zendlex of Zend's
            -- zend_compile.h told "php.h:324:17: error: implicit declaration of function
            -- 'phplex'", and "d_wrap.c:18512:17: note: in expansion of macro 'zendlex'".
            --
            if         in_Header /= ""
              and then Compiler.expanded_Macro (Line) /= ""
            then
               Context.Expanding.include (Place_of (to_String (in_Header)), Compiler.expanded_Macro (Line));
            end if;

            in_Header := (if   Hidden = "" and then Compiler.undeclared_Name (Line, in_Header => True) /= ""
                          then to_unbounded_String (Line)
                          else null_unbounded_String);

            if User /= ""     -- The linker tells the function which each reference after the line is in, once for those which follow each other.
            then
               the_User := to_unbounded_String (user_Name (User));

            elsif Symbol = ""
            then
               the_User := null_unbounded_String;
            end if;

            if Linked /= ""     -- The linker tells of a symbol again for each object which refers to it, and of each overload of a function.
            then
               add (Linked, To => Context.missing_Names);
            end if;

            if Handle_of (Line) /= ""     -- The compiler tells of a check again for each use of the type, as of its warning.
            then
               add (Handle_of (Line), To => Context.handle_Types);

               if         Compiler.handle_Use (Line) /= ""
                 and then not Context.held_Members.contains (Compiler.handle_Use (Line))
               then
                  declare
                     the_Use : constant String := Compiler.handle_Use (Line);
                     Member  : constant String := held_Member (Line, the_Use);
                  begin
                     if Member /= ""
                     then
                        Context.held_Members.insert (the_Use, Member);
                        Context.held_Types  .insert (the_Use, Compiler.handle_Type (Line));
                     end if;
                  end;
               end if;
            end if;

            if         Symbol   /= ""     -- A function of the headers which uses it can not be linked either, though the wrapper does not refer to it.
              and then the_User /= ""
              and then Index (Line, ":(.text") /= 0     -- Not one of data, as of imports.o, which is in no function, though it may follow those which are.
            then
               Context.Users.include (Line, to_String (the_User));
               add (to_String (the_User), To => Context.missing_Names);
            end if;

            if Hidden /= ""     -- The compiler tells of a name again for each function which uses it.
            then
               if Index (Line, " is not a member of '") /= 0
               then
                  add (Hidden, To => Context.member_Names);
               end if;

               if is_Used (Line, Hidden)
               then
                  add (Hidden, To => Used);

               else
                  Unused.include (Hidden);

                  declare
                     There : constant String := name_At (Line, Hidden);
                  begin
                     if There /= ""
                     then
                        Context.Expanding.include (Place_of (Line), There);
                     end if;
                  end;
               end if;
            end if;

            if Scope /= ""     -- The class which the wrapper uses within it may be one which the compiler does not see.
            then
               declare
                  Inner : constant String := name_Within (Line, Scope);
               begin
                  if Inner /= ""
                  then
                     Context.scoped_Names.include (Scope & "::" & Inner, Inner);
                     Context.Scoped.include (Line, Scope & "::" & Inner);
                  end if;
               end;
            end if;

            if type_Name (Line) /= ""
            then
               Types.include (type_Name (Line));
            end if;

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

      for Each of Used     -- A name which is used at one place and not at another is a type, or of the wrapper's own.
      loop
         if         not Unused.contains (Each)
           and then not Types.contains (Each)
         then
            Context.hidden_Names.append (Each);
         end if;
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

      own_Headers : constant Filenames.Vector := the_Module.Bound & the_Module.Known;
      the_Headers :          Filenames.Vector := own_Headers;
      Cursor      :          Positive         := 1;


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

               if own_Headers.contains (Filename)
               then
                  Context.own_Types.include (to_String (Each.Name));
               end if;

               if the_Module.Imported.contains (Filename)
               then
                  Context.module_Types.include (to_String (Each.Name));
               end if;
            end loop;

            Context.Macros.union (the_Header.Macros);

            if         Context.is_CPP
              and then own_Headers.contains (Filename)
            then
               Template.add (Filename, Declaration.Names (Text), To => Context.the_Table);
               Context.the_Uses.include (Filename, Declaration.Uses (Text));
            end if;

            for Each of the_Header.Includes
            loop
               declare
                  Found : constant String := found_File (to_String (Each.Name),
                                                         Folder  => ada.Directories.containing_Directory (Filename),
                                                         Folders => Context.Folders);
               begin
                  if         Found /= ""
                    and then Each.Name /= ""     -- Not a computed include, whose header is not known.
                  then
                     add (Found, To => the_Headers);
                  end if;
               end;
            end loop;
         end;

         Cursor := Cursor + 1;
      end loop;
   end read_Headers;



   function Lines_of (Text : in String) return Filenames.Vector
   --
   -- With no blanks at either end.
   --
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



   procedure read_interface_File (Filename : in String;   Context : in out Fix.Context)
   --
   -- Finds the types which the interface file itself declares, and the '%template' lines of
   -- those interface files which it includes or imports.
   --
   is
      the_Files : Filenames.Vector := [Filename];
      Cursor    : Positive         := 1;
      is_Own    : Boolean          := True;


      function plain_Code (Lines : in Filenames.Vector) return String
      --
      -- But for what is not for SWIG, or is a directive.
      --
      is
         Result   : unbounded_String;
         is_Inner : Boolean := False;
      begin
         for Each of Lines
         loop
            if is_Inner
            then
               is_Inner := not begins_with (Each, "%}");

            elsif begins_with (Each, "%")
            then
               is_Inner := begins_with (Each, "%{") and then Index (Each, "%}") = 0;

            else
               append (Result, Each & LF);
            end if;
         end loop;

         return to_String (Result);
      end plain_Code;

   begin
      while Cursor <= the_Files.last_Index
      loop
         declare
            Lines : constant Filenames.Vector := Lines_of (Header.without_Comments (text_File.load (the_Files (Cursor))));
         begin
            if is_Own
            then
               Template.add (Filename, Declaration.Names (plain_Code (Lines)), To => Context.the_Table);
            end if;

            for Each of Lines
            loop
               declare
                  Included : constant String := Module.Name_in (Each, "%include");
                  Name     : constant String := (if Included = "" then Module.Name_in (Each, "%import") else Included);
                  Found    : constant String := (if Name = "" or else ada.Directories.Extension (Name) /= "i"
                                                 then ""
                                                 else found_File (Name, ada.Directories.containing_Directory (the_Files (Cursor)), Context.Folders));
               begin
                  if Found /= ""
                  then
                     add (Found, To => the_Files);

                  elsif         not is_Own
                       and then begins_with (Each, "%template")
                  then
                     Context.module_Names.append (Each);
                  end if;
               end;
            end loop;
         end;

         is_Own := False;
         Cursor := Cursor + 1;
      end loop;
   end read_interface_File;



   function to_Wanted (Text : in String;   Scope   : in String  := "";
                                           is_Base : in Boolean := False;
                                           Before  : in String  := "";
                                           Within  : in Context) return Wanted_Vector
   --
   -- The instance which the type is, or none when it is of no template.
   --
   is
      the_Instances : constant Template.Vector := Template.to_Instances (Text, Scope, Within.the_Table);
   begin
      if         the_Instances.is_Empty
        and then Index (Text, "<") = 0
      then
         return [];
      end if;

      return [(Instances => the_Instances,
               Key       => (if the_Instances.is_Empty then to_unbounded_String (Text) else the_Instances.last_Element.Key),
               is_Base   => is_Base,
               Before    => to_unbounded_String (Before))];
   end to_Wanted;



   function raw_Types (Message : in String) return Filenames.Vector
   --
   -- The instances of templates which the Message has within '', in the way that SWIG writes
   -- them, such as 'std::vector<(int,std::allocator<(int)>)>'.
   --
   is
      Result : Filenames.Vector;
      Cursor : Positive := Message'First;
      First  : Natural;
      Last   : Natural;
   begin
      loop
         First  := Index (Message, " '", From => Cursor);
         exit when First = 0;

         Last   := Index (Message, "'", From => Natural'Min (First + 2, Message'Last));
         exit when Last = 0;

         if Index (Message (First + 2 .. Last - 1), "<(") /= 0
         then
            add (Message (First + 2 .. Last - 1), To => Result);
         end if;

         Cursor := Last;
      end loop;

      return Result;
   end raw_Types;



   function Wanted_by (Message : in String;   Within : in Context) return Wanted_Vector
   --
   -- The instances of templates which the Message is about.
   --
   is
      the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Message);
      Filename  : constant String                     := absolute (to_String (the_Place.Filename), to_String (Within.Folder));
      Result    :          Wanted_Vector;


      procedure add (the_Wanted : in Wanted_Vector)
      is
      begin
         for Each of the_Wanted
         loop
            if (for all Other of Result => Other.Key /= Each.Key)
            then
               Result.append (Each);
            end if;
         end loop;
      end add;


      function Header_of_Base (Base : in String) return String
      --
      -- That which has the class that is derived from the Base, or "" when the class is a template.
      --
      is
         Template : constant String  := Base (Base'First .. Index (Base & "<", "<") - 1);
         Nearest  :          Integer := 0;     -- Less than zero for a template.
      begin
         if not Within.the_Uses.contains (Filename)     -- The message is of the '%template' line of the class.
         then
            return "";
         end if;

         for Each of Within.the_Uses (Filename)
         loop
            if         (Nearest = 0 or else abs (Each.Line - the_Place.Line) < abs (abs Nearest - the_Place.Line))
              and then (for some the_Type of Each.Types => Index (the_Type, last_Name (Template) & "<") /= 0)
            then
               Nearest := (if Each.is_Template then -Each.Line else Each.Line);
            end if;
         end loop;

         return (if Nearest < 0 then "" else Filename);
      end Header_of_Base;


      procedure add_Quoted
      --
      -- Those which the Message names, such as 'std::vector<(int,std::allocator<(int)>)>'.
      --
      is
         is_Base : constant Boolean := Index (Message, "The base class '") /= 0;
      begin
         for Each of raw_Types (Message)
         loop
            declare
               the_Type : constant String := Template.to_CPP (Each);
            begin
               add (to_Wanted ((if the_Type = "" then Each else the_Type),
                               is_Base => is_Base,
                               Before  => (if is_Base then Header_of_Base (Each) else ""),
                               Within  => Within));
            end;
         end loop;
      end add_Quoted;


      function nearest_Use (Name : in String;   Used : in String := "") return Declaration.Type_Use
      --
      -- That of the declaration of the Name which is nearest to the place of the Message, or of
      -- the one which uses the type that is Used. It has no Types when there is none.
      --
      is
         Nearest  : Declaration.Type_Use := (Line => 1, is_Template => False, others => <>);
         Distance : Natural              := Natural'Last;


         function plain (Name : in String) return String
         --
         -- As an Ada name is made from one of C.
         --
         is
            Result : unbounded_String;
         begin
            for Each of Name
            loop
               if Each /= '_'
               then
                  append (Result, ada.Characters.handling.to_Lower (Each));
               end if;
            end loop;

            return to_String (Result);
         end plain;


         function is_Sought (the_Use : in Declaration.Type_Use) return Boolean
         is (if Used = ""
             then (for some Each of the_Use.Names => plain (Each) in plain (Name) | plain (Name) & "storage")
             else (for some Each of the_Use.Types => Each = Used or else ends_with (Each, "::" & Used)));

      begin
         if Within.the_Uses.contains (Filename)
         then
            for Each of Within.the_Uses (Filename)
            loop
               if         abs (Each.Line - the_Place.Line) < Distance
                 and then not Each.is_Template
                 and then is_Sought (Each)
               then
                  Nearest  := Each;
                  Distance := abs (Each.Line - the_Place.Line);
               end if;
            end loop;
         end if;

         return Nearest;
      end nearest_Use;


      procedure add_Named (Name : in String)
      --
      -- The Name is that of a typedef, which the Message may give without its class.
      --
      is
         the_Use : constant Declaration.Type_Use := nearest_Use ("", Used => last_Name (Name));
      begin
         if (for some Each of Template.to_Instances (Name, "", Within.the_Table) => Each.Text /= "")
         then
            add (to_Wanted (Name, Within => Within));
            return;
         end if;

         for Each of the_Use.Types
         loop
            if         last_Name (Each) = last_Name (Name)
              and then Index (Each, "<") = 0
            then
               add (to_Wanted (Each, to_String (the_Use.Scope), Within => Within));
            end if;
         end loop;
      end add_Named;


      procedure add_Used (Name : in String)
      --
      -- Those which the declaration of the Name uses.
      --
      is
         the_Use : constant Declaration.Type_Use := nearest_Use (Name);
      begin
         for Each of the_Use.Types
         loop
            declare
               the_Wanted : constant Wanted_Vector := to_Wanted (Each, to_String (the_Use.Scope), Within => Within);
            begin
               if         not the_Wanted.is_Empty
                 and then not the_Wanted (1).Instances.is_Empty
               then
                  add (the_Wanted);
               end if;
            end;
         end loop;
      end add_Used;


      function Subject return String
      --
      -- The name of the function or the member which has a type that the Message does not name.
      --
      is
         the_Function : constant String := Quoted (Message, "Unable to bind the function")
                                         & Quoted (Message, "Unable to bind the virtual function");
      begin
         return (if    Index (Message, "one of its types is not known") /= 0
                 then  (if the_Function = "construct" then Quoted (Message, "' of class") else the_Function)
                 elsif         Index (Message, " has a type which is not known")     /= 0
                       or else Index (Message, " is of a class which is not defined") /= 0
                       or else Index (Message, " a type which is not known, so it only reserves") /= 0
                 then  Quoted (Message, "The member")
                 else  "");
      end Subject;


      Base : constant String := Quoted (Message, "Nothing known about base class")
                              & Quoted (Message, "Maybe you forgot to instantiate");
      Name : constant String := Quoted (Message, "Unable to bind the type", After => ", which is not known")
                              & Quoted (Message, ", as its type",           After => " is an instance of a template")
                              & Quoted (Message, ", as its type",           After => " is declared within an instance of a template");
   begin
      add_Quoted;

      if Base /= ""
      then
         add (to_Wanted (Base, is_Base => True,
                               Before  => Header_of_Base (Base),
                               Within  => Within));
      end if;

      if         Name /= ""
        and then Index (Name, "<") = 0
      then
         add_Named (Name);
      end if;

      if         Subject /= ""
        and then Result.is_Empty
      then
         add_Used (Subject);
      end if;

      return Result;
   end Wanted_by;



   procedure read_Wanted (Messages : in String;   Context : in out Fix.Context)
   is
   begin
      for Line of Lines_of (Messages)
      loop
         for Each of raw_Types (Line)
         loop
            Template.read_Namespace (Each, To => Context.the_Table);
         end loop;
      end loop;

      for Line of Lines_of (Messages)
      loop
         if        Index (Line, "not known")       /= 0
           or else Index (Line, "not defined")     /= 0
           or else Index (Line, "template")        /= 0
           or else Index (Line, "known about base") /= 0
         then
            for Each of Wanted_by (Line, Context)
            loop
               declare
                  Cursor : Natural := 1;
               begin
                  while         Cursor <= Context.the_Wanted.last_Index
                       and then Context.the_Wanted (Cursor).Key /= Each.Key
                  loop
                     Cursor := Cursor + 1;
                  end loop;

                  if Cursor > Context.the_Wanted.last_Index
                  then
                     Context.the_Wanted.append (Each);

                  elsif Each.is_Base
                  then
                     Context.the_Wanted (Cursor).is_Base := True;
                     Context.the_Wanted (Cursor).Before  := (if Each.Before = "" then Context.the_Wanted (Cursor).Before else Each.Before);
                  end if;
               end;
            end loop;
         end if;
      end loop;
   end read_Wanted;



   generated_Mark : constant String := "-- This file is generated by SWIG. Please do not modify by hand.";     -- The first line of each Ada file which swig4ada writes.
   same_Words     : constant String := ", as Ada cannot tell it from another of its name.";                     -- Those of swig4ada's warning 861 of a function which it so leaves out.


   procedure find_same_Profiles (Messages : in String;   Context : in out Fix.Context)
   --
   -- Each warning 861 that Ada can not tell a function from another of its name, which a
   -- '%rename' of it may bind (Fixes_for's add_Renames).
   --
   is
      First : Positive := Messages'First;
      Last  : Natural;
   begin
      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         if         Index (Messages (First .. Last), " Warning 861: ") /= 0
           and then Index (Messages (First .. Last), same_Words)      /= 0
         then
            Filenames.add (Messages (First .. Last), To => Context.same_Profiles);
         end if;

         First := Last + 2;
      end loop;
   end find_same_Profiles;


   procedure find_left_Bodies (Messages : in String;   Context : in out Fix.Context)
   --
   -- Of each message that the spec of a body allows none, the body, where swig4ada wrote it, by
   -- its first line, as one of the user's own is not to be removed: one which an earlier run
   -- wrote with '-thicken', beside a spec which a run without it wrote. swig4ada removes no
   -- file, and GNAT finds a body by its name, so that the project of the binding fails at it.
   --
   is
      First : Positive := Messages'First;
      Last  : Natural;
   begin
      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         declare
            Left : constant String := Compiler.left_Body (Messages (First .. Last));
         begin
            if Left /= ""
            then
               declare
                  Name : constant String := absolute (Left, to_String (Context.Folder));
               begin
                  if is_Readable (Name)
                  then
                     declare
                        Text : constant String := text_File.load (Name);
                     begin
                        if         Text'Length >= generated_Mark'Length
                          and then Text (Text'First .. Text'First + generated_Mark'Length - 1) = generated_Mark
                        then
                           Filenames.add (Name, To => Context.left_Bodies);
                        end if;
                     end;
                  end if;
               end;
            end if;
         end;

         First := Last + 2;
      end loop;
   end find_left_Bodies;



   procedure find_Folders (Messages : in String;   Filename : in String;
                                                   Context  : in out Fix.Context)
   --
   -- Of each message that the compiler of the wrapper does not find a header which another
   -- includes, the folder of the tree of the library of that one which has it
   -- (Filenames.folder_Within), which its own build gives the compiler, and which neither
   -- the draft nor pkg-config found, as the header which includes it is one which the draft
   -- does not follow: thrust's system/cuda/config.h includes <cub/detail/detect_cuda_runtime.cuh>,
   -- of TensorFlow's third_party/gpus/cuda/cub, which then includes <cuda_runtime_api.h>, of
   -- its third_party/gpus/cuda/include; tsl's fingerprint.h <farmhash.h>, of its
   -- external/farmhash_archive/src. Not where the wrapper includes it, as its includes are
   -- those of the interface file.
   --
   is
      the_Wrapper : constant String := Compiler.wrapper_Name (Filename, to_String (Context.Options));
      the_Tree    : Filenames.Tree;
      First       : Positive := Messages'First;
      Last        : Natural;
   begin
      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         declare
            Line    : String renames Messages (First .. Last);
            Missing : constant String := Compiler.missing_Header (Line);
         begin
            if Missing /= ""
            then
               declare
                  the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Line);
                  Includer  : constant String := absolute (to_String (the_Place.Filename), to_String (Context.Folder));
               begin
                  if         the_Place.Line /= 0
                    and then Includer /= the_Wrapper
                    and then is_Readable (Includer)
                  then
                     declare
                        Folder : constant String := Filenames.folder_Within (Missing, Includer, the_Tree);
                     begin
                        if Folder /= ""
                        then
                           Context.found_Folders.include (Line, Folder);
                        end if;
                     end;
                  end if;
               end;
            end if;
         end;

         First := Last + 2;
      end loop;
   end find_Folders;



   function is_Implicit (Message : in String;   Wrapper : in String;
                                                Folder  : in String) return Boolean
   --
   -- Whether the Message is gcc's that a header (not the Wrapper) calls a function which is not
   -- declared ("zend_operators.h:236:29: error: implicit declaration of function 'memrchr'").
   --
   is
   begin
      if Index (Message, ": implicit declaration of function '") = 0
      then
         return False;
      end if;

      declare
         the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Message);
      begin
         return         the_Place.Line /= 0
               and then absolute (to_String (the_Place.Filename), Folder) /= Wrapper;
      end;
   end is_Implicit;



   procedure find_Renamed (Messages : in String;   Filename : in String;
                                                   Context  : in out Fix.Context)
   --
   -- Of each error of the compiler of the wrapper at a call, where its note after it tells of
   -- an argument of another function, of a header, which a macro of the headers of the name
   -- which the wrapper calls makes the call one of (Context.Macros, so after read_Headers), that
   -- macro, which is to be undefined after the headers, so that the wrapper calls the function
   -- which they declare by the name: ncurses' C++ header cursesw.h defines curses.h's addchstr
   -- as CUR_addchstr, an inline function of its own whose parameter is a 'chtype *', where
   -- curses.h declares one of 'const chtype *', and the wrapper's call of it failed ("invalid
   -- conversion from 'const unsigned int*' to 'chtype*'"). Where the libraries lack the
   -- function, the link of the next run tells so.
   --
   is
      the_Wrapper : constant String := Compiler.wrapper_Name (Filename, to_String (Context.Options));
      Noted       : constant String := ": note: initializing argument ";
      Text        : unbounded_String;
      Read        : Boolean := False;     -- Whether the Text has been read.
      Error       : unbounded_String;     -- The latest error, where it is of the wrapper,
      Error_Line  : Natural  := 0;        -- and its line.
      First       : Positive := Messages'First;
      Last        : Natural;


      function wrapper_Line (Number : in Positive) return String
      is
         Start : Natural := 1;
      begin
         if not Read
         then
            Text := to_unbounded_String (if is_Readable (the_Wrapper) then text_File.load (the_Wrapper) else "");
            Read := True;
         end if;

         for Each in 2 .. Number
         loop
            Start := Index (Text, [1 => LF], From => Start);

            if Start = 0
            then
               return "";
            end if;

            Start := Start + 1;
         end loop;

         declare
            Line_End : constant Natural := Index (Text, [1 => LF], From => Start);
         begin
            return Slice (Text, Start, (if Line_End = 0 then Length (Text) else Line_End - 1));
         end;
      end wrapper_Line;


      function reached_Function (Note : in String) return String
      --
      -- 'CUR_addchstr' of "note: initializing argument 1 of 'int CUR_addchstr(chtype*)'", less
      -- its type and its scopes, else "".
      --
      is
         Of_Quote : constant Natural := Index (Note, " of '", From => Index (Note, Noted));
         Open     : constant Natural := (if Of_Quote = 0 then 0 else Index (Note, "(", From => Of_Quote));
         Start    :          Natural;
      begin
         if Open = 0
         then
            return "";
         end if;

         Start := Open - 1;

         while Start > Of_Quote + 4 and then Note (Start) in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '_'
         loop
            Start := Start - 1;
         end loop;

         return Note (Start + 1 .. Open - 1);
      end reached_Function;


      procedure add_Called (Line : in String;   Reached : in String)
      --
      -- Of the names which the Line calls, the first which is a macro of the headers but the
      -- Reached.
      --
      is
         Cursor : Positive := Line'First;
      begin
         while Cursor <= Line'Last
         loop
            if Line (Cursor) in 'A' .. 'Z' | 'a' .. 'z' | '_'
              and then (Cursor = Line'First or else Line (Cursor - 1) not in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '_' | '.' | '>')
            then
               declare
                  Name_Last : Positive := Cursor;
                  After     : Natural;
               begin
                  while Name_Last < Line'Last and then Line (Name_Last + 1) in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '_'
                  loop
                     Name_Last := Name_Last + 1;
                  end loop;

                  After := Name_Last + 1;

                  while After <= Line'Last and then Line (After) = ' '
                  loop
                     After := After + 1;
                  end loop;

                  if         After <= Line'Last
                    and then Line (After) = '('
                    and then Line (Cursor .. Name_Last) /= Reached
                    and then Context.Macros.contains (Line (Cursor .. Name_Last))
                  then
                     Context.Renaming.include (to_String (Error), Line (Cursor .. Name_Last));
                     Context.Reached .include (to_String (Error), Reached);
                     return;
                  end if;

                  Cursor := Name_Last + 1;
               end;
            else
               Cursor := Cursor + 1;
            end if;
         end loop;
      end add_Called;

   begin
      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         declare
            Line      : String renames Messages (First .. Last);
            the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Line);
            File      : constant String := (if the_Place.Line = 0 then ""
                                            else absolute (to_String (the_Place.Filename), to_String (Context.Folder)));
         begin
            if Index (Line, ": error: ") /= 0
            then
               if File = the_Wrapper
               then
                  Error      := to_unbounded_String (Line);
                  Error_Line := the_Place.Line;
               else
                  Error      := Null_unbounded_String;
               end if;

            elsif         Error /= ""
              and then Index (Line, Noted) /= 0
              and then File /= ""
              and then File /= the_Wrapper
            then
               declare
                  Reached : constant String := reached_Function (Line);
               begin
                  if Reached /= ""
                  then
                     add_Called (wrapper_Line (Error_Line), Reached);
                  end if;
               end;

               Error := Null_unbounded_String;     -- As a note tells but of the error ahead of it.
            end if;
         end;

         First := Last + 2;
      end loop;
   end find_Renamed;



   procedure find_Standards (Messages : in String;   Filename : in String;
                                                     Context  : in out Fix.Context)
   --
   -- Of each error of the compiler of the wrapper in a header, where gcc's note after it tells
   -- that the header uses a name of the C or C++ library without including the header of the
   -- library which declares it (Compiler.standard_Header), that name and that header: boost
   -- compute's detail/parameter_cache.hpp uses std::map without including <map>, which it has
   -- only where BOOST_COMPUTE_USE_OFFLINE_CACHE is defined, by property_tree, so that the
   -- wrapper of a draft which follows it does not compile. Not of an error of the wrapper, as
   -- its includes are swig4ada's.
   --
   is
      the_Wrapper : constant String := Compiler.wrapper_Name (Filename, to_String (Context.Options));
      Error       : unbounded_String;     -- The latest error, where it is of a header,
      Error_File  : unbounded_String;     -- and that header.
      First       : Positive := Messages'First;
      Last        : Natural;
   begin
      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         declare
            Line      : String renames Messages (First .. Last);
            the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Line);
            File      : constant String := (if the_Place.Line = 0 then ""
                                            else absolute (to_String (the_Place.Filename), to_String (Context.Folder)));
         begin
            if        Index (Line, ": error: ")   /= 0
              or else Index (Line, ": warning: ") /= 0
            then
               if File /= "" and then File /= the_Wrapper
               then
                  Error      := to_unbounded_String (Line);
                  Error_File := to_unbounded_String (File);
               else
                  Error      := Null_unbounded_String;
                  Error_File := Null_unbounded_String;
               end if;

            elsif         Error /= ""
              and then File = Error_File
              and then Compiler.standard_Header (Line) /= ""
              and then not Context.Standards.contains (to_String (Error))
              and then Index (to_String (Error), ": error: ") /= 0
            then
               Context.Standards.insert (to_String (Error), (Class   => to_unbounded_String (Compiler.standard_Name   (Line)),
                                                             Include => to_unbounded_String (Compiler.standard_Header (Line))));
            end if;
         end;

         First := Last + 2;
      end loop;
   end find_Standards;



   procedure find_Features (Messages : in String;   Filename : in String;
                                                    Context  : in out Fix.Context)
   --
   -- A library of C may define a macro of the features of the C library, as _GNU_SOURCE,
   -- which glibc reads only where it is defined ahead of its first header, as the library's
   -- own build includes the header first (php's php_config.h, Python's pyconfig.h). The
   -- wrapper includes the C library's headers ahead of the library's, so glibc then does not
   -- declare what the library's inline functions call, as php's zend_operators.h's
   -- 'memrchr'. Where gcc tells that a header calls a function which is not declared, it is
   -- asked what the wrapper defines that the C library does not define itself
   -- (Compiler.wrapper_Macros: glibc's features.h defines _DEFAULT_SOURCE), and of the macros
   -- of features which but add declarations (not _POSIX_C_SOURCE nor _XOPEN_SOURCE, which hide
   -- those of other standards, nor _FILE_OFFSET_BITS, which changes the size of types), each
   -- which it so defines, and which the options do not, is to be given in the options, with
   -- its body, so that the compiler has it ahead of the C library's first header. Not in C++,
   -- as g++ defines _GNU_SOURCE itself.
   --
   is
      Features    : constant Filenames.Vector := ["_GNU_SOURCE", "_DEFAULT_SOURCE", "_BSD_SOURCE", "_LARGEFILE_SOURCE", "_LARGEFILE64_SOURCE"];
      Options     : constant String           := to_String (Context.Options);
      the_Wrapper : constant String           := Compiler.wrapper_Name (Filename, Options);
      First       : Positive := Messages'First;
      Last        : Natural;
   begin
      if Context.is_CPP
      then
         return;
      end if;

      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         if is_Implicit (Messages (First .. Last), the_Wrapper, to_String (Context.Folder))
         then
            Context.feature_Users.include (Messages (First .. Last));
         end if;

         First := Last + 2;
      end loop;

      if Context.feature_Users.is_Empty
      then
         return;
      end if;

      declare
         Defined : constant Header.Definition_Map := Compiler.wrapper_Macros (Filename, Options);
      begin
         for Name of Features
         loop
            if Defined.contains (Name)
            then
               declare
                  Definition : constant String := Defined (Name);
                  the_Body   : constant String := ada.Strings.fixed.trim (Definition (Definition'First + Name'Length .. Definition'Last),
                                                                          ada.Strings.Both);
                  Option     : constant String := "-D" & Name & "=" & the_Body;
               begin
                  if         ada.Strings.fixed.Index (the_Body, ada.Strings.maps.to_Set (" " & HT & '"' & ''')) = 0     -- As it is to be one word of the options.
                    and then Module.with_Definition (Options, Option) /= Options
                  then
                     Context.Features.append (Option);
                  end if;
               end;
            end if;
         end loop;
      end;
   end find_Features;



   procedure find_Definitions (Messages   : in     String;   Filename : in String;
                               the_Module : in     Module.item;
                               Context    : in out Fix.Context)
   --
   -- Of each message that the wrapper uses a class whole which the headers but declare
   -- (Compiler.incomplete_Type), as MLIR's Value.h returns the mlir::StringAttr of IR/Attributes.h's
   -- 'class StringAttr;', the header of the library's tree which defines it, as the wrapper may
   -- include it, which the library's users include for it: BuiltinAttributes.h, which defines
   -- it by an include of BuiltinAttributes.h.inc. The tree is looked in from the folder of the
   -- declaration which g++ tells of ("forward declaration of 'class mlir::StringAttr'"), else
   -- of the first header which the interface file binds, and then from each folder above that,
   -- up to its root (Filenames.tree_Root), so that the nearest definition is found, and the
   -- whole of a large tree is read only where it must be (0.75 s for boost's, 1.25 s for
   -- TensorFlow's). A definition must have the scopes of the class, no more nor less
   -- (Declaration.Names), as boost's interprocess has its own shared_ptr; none is taken where
   -- two headers as near define it, but where one of them is named after the class, as
   -- boost/smart_ptr/shared_ptr.hpp is, and serialization/detail/shared_ptr_nmt_132.hpp, of
   -- compilers without member templates, is not, else where one is in fewer folders below
   -- those which it shares with the declaration's, as TensorFlow's descriptor.pb.h of
   -- google/protobuf is, of FeatureSetDefaults, and its copies in Bazel's
   -- _virtual_includes/*/google/protobuf, below it, are not. A file which is not a header, as an '.inc',
   -- is taken by the header of its folder which includes it, that of its name less its
   -- extension first.
   --
   -- Where no header defines it, and g++ tells that a header requires it at the declaration of a
   -- function which C++ is to define ('= default'), but a destructor, which the class is bound
   -- with, that function is left out, as nothing else makes it compile: grpc's work_serializer.h
   -- declares 'WorkSerializer (WorkSerializer&&) noexcept = default;', which destroys an
   -- OrphanablePtr<WorkSerializerImpl>, a class which only grpc's source defines, so that any
   -- program which moves one stops, and the wrapper, which binds the move constructor, stops
   -- alike. It is named with its parameters, as the header has them, so that the other
   -- constructors are bound: 'grpc_core::WorkSerializer::WorkSerializer (WorkSerializer&&)'.
   --
   -- Of each error of g++ that a header uses a name which is not declared there
   -- (Compiler.unknown_Name), the header of the library's tree which defines it as a type (a
   -- class, an enumeration, a typedef or an alias), as the header has it only by another which
   -- its users include ahead of it: boost asio's detail/reactive_socket_recvfrom_op.hpp uses
   -- the socket_base of socket_base.hpp, and boost compute's functional/get.hpp the remove_cv
   -- of boost's type_traits/remove_cv.hpp, without including them, so that the wrapper of a
   -- draft which follows either does not compile. The name is looked for in the scope which
   -- g++ tells, else in the scopes of the declaration of the header which the line is within,
   -- and in none, as C++ looks it up from there; a type after a macro which may open a
   -- namespace (Declaration's is_Hidden) counts where it ends the name, as thrust's
   -- iterator_traits, within THRUST_NAMESPACE_BEGIN, is thrust::iterator_traits. The tree is
   -- looked in from the folder of that header, as for a class which the wrapper uses whole, for
   -- at most 8 names a run, as g++ may tell of hundreds in a header which is not to be read
   -- alone, and each search may read the whole of a large tree: Fix all makes a round more for
   -- those which follow.
   --
   -- Of each warning 862 that the interface does not show a class ahead of an override which
   -- returns it, where the function which it overrides returns a base of it, the header which
   -- defines the class, as an '%import' of it ahead shows swig4ada the class with its bases, so
   -- that it knows whether C++ adjusts the result, and so gives the override a place of its own
   -- among the virtual functions of its class. Where swig4ada can not tell, it takes the
   -- override to have none, so that a call of a virtual function which is declared after it
   -- reaches another function, where the class has such a base after its first, or a virtual
   -- one: 'Glint *lit ()' over 'Flare *lit ()', of 'struct Glint : Other, Flare'. The tree is
   -- looked in from the folder of the header which the warning is at, for the class in the
   -- scopes of the override's class, the innermost first, as C++ looks it up from there.
   --
   -- The tree is looked in once for each class and each folder which a search starts at, and
   -- each file is read once for each class: swig4ada tells 113 times that a draft of xla's
   -- stream_executor/platform_manager.h does not show '::google::protobuf::internal::ClassData'
   -- ahead of the 'GetClassData' of a message of protobuf's, from 13 '.pb.h' headers in 7
   -- folders, and each search read the whole of TensorFlow's tree again, as protobuf's headers
   -- are in another folder.
   --
   is
      package Truth_Maps is new ada.Containers.indefinite_ordered_Maps (String, Boolean);

      the_Wrapper : constant String := Compiler.wrapper_Name (Filename, to_String (Context.Options));
      Looked_up   : Name_Maps.Map;     -- Of each class, the header which defines it, as an '#include' names it, else "".
      Searched    : Name_Maps.Map;     -- Of each search of the tree, by its classes and the folder which it starts at, the
                                       -- header found, else "".
      Defines     : Truth_Maps.Map;    -- Of each file read in a search, by its classes and the file's name, whether it defines
                                       -- one of them.
      Declarers   : Name_Maps.Map;     -- Of each search for a name which g++ tells a header uses without its declaration, by the folder of
                                       -- the header and the names looked for, the header found, as an '#include' names it, else "".
      Header_Uses : Use_Maps.Map;      -- The declarations of each header which g++ tells uses such a name.
      most_Size   : constant := 2 ** 21;     -- Of a file which is read, as a larger one may take seconds.
      most_Depth  : constant := 12;          -- Of the folders, as a link to a folder above would else be followed for ever.
      most_Names  : constant := 8;           -- Of the searches for such names, a run.

      package Sorting is new Filenames.Vectors.generic_Sorting;


      function is_Header (File : in String) return Boolean
      is (ada.Directories.Extension (File) in "" | "h" | "hh" | "hpp" | "hxx" | "H");


      function is_Source (File : in String) return Boolean
      --
      -- Whether it may define a class: a header, or a file which a header includes.
      --
      is (        is_Header (File)
          or else ada.Directories.Extension (File) in "inc" | "def" | "inl" | "ipp" | "tcc" | "tpp" | "cuh");


      function includes (Text : in String;   Name : in String) return Boolean
      --
      -- Whether the Text has an '#include' of a file of the simple Name.
      --
      is
         Found : Natural := Index (Text, Name);
      begin
         while Found /= 0
         loop
            declare
               Line_First : constant Natural := Index (Text (Text'First .. Found), [1 => LF], Going => ada.Strings.Backward) + 1;
               After      : constant Natural := Found + Name'Length;
            begin
               if         Found > Text'First
                 and then Text (Found - 1) in '"' | '<' | '/'
                 and then After <= Text'Last
                 and then Text (After) in '"' | '>'
                 and then Index (Text (Natural'Max (Line_First, Text'First) .. Found), "include") /= 0
               then
                  return True;
               end if;
            end;

            Found := Index (Text, Name, From => Found + 1);
         end loop;

         return False;
      end includes;


      function Start_of (Class : in String) return String
      --
      -- The header of the declaration of the Class which g++ tells of, else the first which the
      -- interface file binds, else "".
      --
      is
         First : Positive := Messages'First;
         Last  : Natural;
      begin
         while First <= Messages'Last
         loop
            Last := Index (Messages, [1 => LF], From => First);
            Last := (if Last = 0 then Messages'Last else Last - 1);

            if Compiler.declared_Class (Messages (First .. Last)) = Class
            then
               declare
                  the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Messages (First .. Last));
                  Header    : constant String := absolute (to_String (the_Place.Filename), to_String (Context.Folder));
               begin
                  if the_Place.Line /= 0 and then is_Readable (Header)
                  then
                     return Header;
                  end if;
               end;
            end if;

            First := Last + 2;
         end loop;

         return (if the_Module.Bound.is_Empty then "" else the_Module.Bound.first_Element);
      end Start_of;


      function Shared (Folder : in String;   Other : in String) return Natural
      --
      -- How many folders the names of the two begin with alike.
      --
      is
         Result : Natural := 0;
      begin
         for Each in 0 .. Natural'Min (Folder'Length, Other'Length) - 1
         loop
            exit when Folder (Folder'First + Each) /= Other (Other'First + Each);

            if Folder (Folder'First + Each) = '/'
            then
               Result := Result + 1;
            end if;
         end loop;

         return Result;
      end Shared;


      function Header_of (File : in String) return String
      --
      -- The File, where it is a header, else the header of its folder which includes it, that of
      -- its name less its extension first (BuiltinAttributes.h of BuiltinAttributes.h.inc), else "".
      --
      is
         use ada.Directories;

         Folder  : constant String := containing_Directory (File);
         Simple  : constant String := simple_Name (File);
         Stem    : constant String := Folder & "/" & base_Name (File);
         Headers : Filenames.Vector;     -- Those of the Folder.
      begin
         if is_Header (File)
         then
            return File;

         elsif         is_Header (Stem)
              and then is_Readable (Stem)
              and then includes (text_File.load (Stem), Simple)
         then
            return Stem;
         end if;

         declare
            the_Search : Search_Type;
            the_Entry  : Directory_Entry_Type;
         begin
            start_Search (the_Search, Folder, "", [Ordinary_File => True, others => False]);

            while more_Entries (the_Search)
            loop
               get_next_Entry (the_Search, the_Entry);

               if         is_Header (simple_Name (the_Entry))
                 and then Size (the_Entry) <= most_Size
               then
                  Headers.append (full_Name (the_Entry));
               end if;
            end loop;

            end_Search (the_Search);
         end;

         Sorting.sort (Headers);

         for Each of Headers
         loop
            if includes (text_File.load (Each), Simple)
            then
               return Each;
            end if;
         end loop;

         return "";
      end Header_of;


      function defining_Header (Classes  : in Filenames.Vector;   Start : in String;
                                any_Type : in Boolean := False) return String
      --
      -- That which defines one of the Classes, nearest to the Start, else "". They are of one
      -- last name, in scopes which differ. Where any_Type, they may be any type which is
      -- defined, as an enumeration, a typedef or an alias, and one after a macro which may open
      -- a namespace counts where it ends one of them, and the search goes no higher than the
      -- folder named 'include' which the Start is below (Filenames.likely_Root), where that is
      -- within the tree, as the library's own root: TensorFlow's copy of CUDA's
      -- cooperative_groups/details/info.h uses its '__forceinline__', and each search read the
      -- whole of TensorFlow's tree for it, 2.6 s.
      --
      is
         use ada.Directories;

         Tree  : constant String := Filenames.tree_Root (Start);
         Own   : constant String := Filenames.likely_Root (Start);
         Root  : constant String := (if         any_Type
                                       and then Tree /= ""
                                       and then is_Within (Own, Folder => Tree) then Own
                                                                                else Tree);
         Name  : constant String := last_Name (Classes.first_Element);
         Found : Filenames.Vector;


         function Key_of (Classes : in Filenames.Vector) return String     -- The Classes, each on a line of its own.
         is
            Result : unbounded_String;
         begin
            for Each of Classes
            loop
               append (Result, Each & LF);
            end loop;

            return to_String (Result);
         end Key_of;

         Key : constant String := (if any_Type then "*" & LF else "") & Key_of (Classes);


         function has_Head (Text : in String) return Boolean
         --
         -- Whether the Name is in the Text as that of a class which is defined there, as by
         -- 'class Name {', 'class Name : public Base' or 'class Name final', or where any_Type,
         -- of a typedef or an alias ('Name;', 'using Name ='), before Declaration reads it, as
         -- that takes far longer.
         --
         is
            function is_Word (Each : in Character) return Boolean
            is (Each in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_');

            At_Name : Natural := Index (Text, Name);
         begin
            while At_Name /= 0
            loop
               declare
                  After : Positive := At_Name + Name'Length;
               begin
                  if not (At_Name > Text'First and then is_Word (Text (At_Name - 1)))
                  then
                     while After <= Text'Last and then Text (After) in ' ' | HT | CR | LF
                     loop
                        After := After + 1;
                     end loop;

                     if After <= Text'Last
                     then
                        if        Text (After) = '{'
                          or else (Text (After) = ':' and then (After = Text'Last or else Text (After + 1) /= ':'))
                          or else (         After + 5 <= Text'Last
                                   and then Text (After .. After + 4) = "final"
                                   and then not is_Word (Text (After + 5)))
                          or else (         any_Type
                                   and then (        Text (After) = ';'
                                             or else (Text (After) = '=' and then (After = Text'Last or else Text (After + 1) /= '='))))
                        then
                           return True;
                        end if;
                     end if;
                  end if;
               end;

               At_Name := Index (Text, Name, From => At_Name + 1);
            end loop;

            return False;
         end has_Head;


         function defines_One (File : in String) return Boolean     -- Whether the File defines one of the Classes.
         is
            Text : constant String := text_File.load (File);


            function fits (Each : in Declaration.Type_Name) return Boolean
            is
               Defined : constant String := to_String (Each.Name);
            begin
               return         Each.is_Defined
                      and then (        Classes.contains (Defined)
                                or else (         any_Type
                                         and then Each.is_Hidden
                                         and then (for some Class of Classes => ends_with (Class, "::" & Defined))));
            end fits;

         begin
            return         Index (Text, Name) /= 0
                   and then has_Head (Text)
                   and then (for some Each of Declaration.Names (Text) => fits (Each));
         end defines_One;


         procedure look_in (Folder : in String;   Skip : in String;   Depth : in Positive := 1)
         --
         -- Each file of the Folder and of those within it, but of the Skip, which was looked in.
         --
         is
            the_Search : Search_Type;
            the_Entry  : Directory_Entry_Type;
            Inner      : Filenames.Vector;
         begin
            start_Search (the_Search, Folder, "", [Directory => True, Ordinary_File => True, others => False]);

            while more_Entries (the_Search)
            loop
               get_next_Entry (the_Search, the_Entry);

               declare
                  Simple : constant String := simple_Name (the_Entry);
                  Full   : constant String := Folder & "/" & Simple;
               begin
                  if Simple = "." or else Simple = ".." or else Full = Skip
                  then
                     null;

                  elsif ada.Directories.Kind (the_Entry) = Directory
                  then
                     Inner.append (Full);

                  elsif         is_Source (Simple)
                       and then Size (the_Entry) <= most_Size
                  then
                     if not Defines.contains (Key & Full)
                     then
                        Defines.insert (Key & Full, defines_One (Full));
                     end if;

                     if Defines (Key & Full)
                     then
                        Found.append (Full);
                     end if;
                  end if;
               end;
            end loop;

            end_Search (the_Search);

            if Depth < most_Depth
            then
               for Each of Inner
               loop
                  look_in (Each, Skip, Depth + 1);
               end loop;
            end if;

         exception
            when ada.IO_Exceptions.Name_Error | ada.IO_Exceptions.Use_Error =>
               null;
         end look_in;


         Here   : constant String := containing_Directory (Start);
         Folder : unbounded_String;
         Done   : unbounded_String;

      begin
         if Root = "" or else not (Here = Root or else is_Within (Here, Folder => Root))
         then
            return "";
         end if;

         if Searched.contains (Key & Here)
         then
            return Searched (Key & Here);
         end if;

         Folder := to_unbounded_String (Here);

         loop
            look_in (to_String (Folder), Skip => to_String (Done));
            exit when not Found.is_Empty or else Folder = Root;

            Done   := Folder;
            Folder := to_unbounded_String (containing_Directory (to_String (Folder)));
         end loop;

         -- The nearest, and of those as near, one named after the Class, where it is alone.
         --
         declare
            function Plain (Name : in String) return String
            --
            -- The Name, in lower case, less its '_'s.
            --
            is
               Result : unbounded_String;
            begin
               for Each of ada.Characters.handling.to_Lower (Name)
               loop
                  if Each /= '_'
                  then
                     append (Result, Each);
                  end if;
               end loop;

               return to_String (Result);
            end Plain;

            function is_Named (File : in String) return Boolean
            is
               Simple : constant String  := simple_Name (File);
               Dot    : constant Natural := Index (Simple, ".");
            begin
               return Plain (if Dot = 0 then Simple else Simple (Simple'First .. Dot - 1)) = Plain (Name);
            end is_Named;

            function Depth_of (Folder : in String) return Natural     -- How many folders it is within.
            is (ada.Strings.fixed.count (Folder, "/"));

            Best      : unbounded_String;
            Nearest   : Integer := -1;
            Least     : Natural := Natural'Last;     -- Of the folders below those shared, of the Best.
            was_Named : Boolean := False;
            is_Tied   : Boolean := False;
         begin
            for Each of Found
            loop
               declare
                  Header : constant String  := Header_of (Each);
                  Folder : constant String  := containing_Directory (Each) & "/";
                  Near   : constant Natural := Shared (Folder, Here & "/");
                  Below  : constant Natural := Depth_of (Folder) - Near;     -- As a copy of it within the folder is further, as Bazel's
                  Named  : constant Boolean := is_Named (Each) or else is_Named (Header);     -- _virtual_includes/*/google/protobuf are of protobuf's.
               begin
                  if Header = ""
                  then
                     null;

                  elsif     Near > Nearest
                    or else (Near = Nearest and then Named and then not was_Named)
                    or else (Near = Nearest and then Named = was_Named and then Below < Least)
                  then
                     Best      := to_unbounded_String (Header);
                     Nearest   := Near;
                     Least     := Below;
                     was_Named := Named;
                     is_Tied   := False;

                  elsif         Near   = Nearest
                       and then Named  = was_Named
                       and then Below  = Least
                       and then Header /= Best
                  then
                     is_Tied := True;
                  end if;
               end;
            end loop;

            Searched.insert (Key & Here, (if is_Tied then "" else to_String (Best)));
            return Searched (Key & Here);
         end;
      end defining_Header;


      function include_Name (Header : in String) return String
      --
      -- The Header, as the compiler of the wrapper finds it by '#include': from a folder of the
      -- options, that of the interface file, which Compile gives it after them, or one of the
      -- compiler's own, by the shortest name which the compiler finds it by, in <>, else by its
      -- full name, in "", as an interface file which names it so is bound to the place.
      --
      is
         Folders : Filenames.Vector := Context.Folders;
         Best    : unbounded_String;


         function first_Having (Name : in String) return String
         is
         begin
            for Each of Folders
            loop
               if is_Readable (Each & "/" & Name)
               then
                  return Each;
               end if;
            end loop;

            return "";
         end first_Having;

      begin
         Folders.append (to_String (Context.Folder));

         for Each of Compiler.search_Folders (is_CPP => True)
         loop
            Folders.append (Each);
         end loop;

         for Each of Folders
         loop
            if is_Within (Header, Folder => Each)
            then
               declare
                  Name : constant String := Header (Header'First + Each'Length + 1 .. Header'Last);
               begin
                  if         first_Having (Name) = Each
                    and then (Best = "" or else Name'Length < Length (Best))
                  then
                     Best := to_unbounded_String (Name);
                  end if;
               end;
            end if;
         end loop;

         return (if Best = "" then '"' & Header & '"' else '<' & to_String (Best) & '>');
      end include_Name;


      function defaulted_Function (the_Place : in swig4ada_GUI.Message.Place) return String
      --
      -- Where the_Place, of a header, is within the declaration of a function which C++ is to
      -- define, but a destructor, that function with its scopes and its parameters, as an
      -- '%ignore' names one overload: 'grpc_core::WorkSerializer::WorkSerializer (WorkSerializer&&)'.
      -- Else "".
      --
      is
         Header : constant String := absolute (to_String (the_Place.Filename), to_String (Context.Folder));
      begin
         if        the_Place.Line = 0
           or else Header = the_Wrapper
           or else not is_Readable (Header)
           or else ada.Directories.Size (Header) not in 0 .. most_Size
         then
            return "";
         end if;

         declare
            Text     : constant String                 := text_File.load (Header);
            the_Uses : constant Declaration.Use_Vector := Declaration.Uses (Text);
            Begun    : constant Natural                := Declaration.begun_At (the_Place.Line, the_Uses);
         begin
            if Begun = 0
            then
               return "";
            end if;

            declare
               Lines : constant String := Declaration.declaration_Text (Text, Begun, Most => 8);
               Plain :          String := Lines;
               Open  :          Natural;
               Close :          Natural;
               Depth :          Natural := 0;
               Start :          Natural;
               Scope :          unbounded_String;
            begin
               for Each of Plain
               loop
                  if Each in LF | HT | CR
                  then
                     Each := ' ';
                  end if;
               end loop;

               declare
                  Trimmed : constant String := trim (Plain, ada.Strings.Both);
                  Before  : constant String := (if ends_with (Trimmed, ";") then trim (Trimmed (Trimmed'First .. Trimmed'Last - 1), ada.Strings.Right)
                                                                            else "");     -- Less its ';'.
               begin
                  if        not ends_with (Before, "default")
                    or else not ends_with (trim (Before (Before'First .. Before'Last - 7), ada.Strings.Right), "=")
                    or else Begun + ada.Strings.Fixed.Count (Lines, [1 => LF]) < the_Place.Line     -- The place is after its end.
                  then
                     return "";
                  end if;
               end;

               Open := Index (Plain, "(");

               if Open = 0
               then
                  return "";
               end if;

               Close := Open;

               loop     -- To the parenthesis which closes the parameters.
                  if Plain (Close) = '('
                  then
                     Depth := Depth + 1;

                  elsif Plain (Close) = ')'
                  then
                     Depth := Depth - 1;
                     exit when Depth = 0;
                  end if;

                  Close := Close + 1;

                  if Close > Plain'Last
                  then
                     return "";
                  end if;
               end loop;

               Start := Open - 1;

               while Start >= Plain'First and then Plain (Start) = ' '
               loop
                  Start := Start - 1;
               end loop;

               declare
                  Name_Last : constant Natural := Start;
               begin
                  while         Start >= Plain'First
                    and then Plain (Start) not in ' ' | '&' | '*' | ',' | '(' | ')'
                  loop
                     Start := Start - 1;
                  end loop;

                  declare
                     Name     : constant String  := Plain (Start + 1 .. Name_Last);
                     Operator : constant Natural := Index (Plain (Plain'First .. Name_Last), "operator", Going => ada.Strings.Backward);
                     Whole    : constant String  := (if Operator /= 0 and then Index (Name, "operator") = 0
                                                     then ""                                              -- As of 'operator =', which is not looked for.
                                                     elsif Operator /= 0
                                                     then Name (Index (Name, "operator") .. Name'Last)     -- As of '&operator='.
                                                     else Name);
                     Params   : unbounded_String;
                     was_Blank : Boolean := False;
                  begin
                     if        Whole = ""
                       or else Whole (Whole'First) = '~'     -- A destructor, which the class is bound with.
                     then
                        return "";
                     end if;

                     for Each of Plain (Open + 1 .. Close - 1)
                     loop
                        if Each = ' '
                        then
                           was_Blank := True;
                        else
                           if was_Blank and then Length (Params) /= 0
                           then
                              append (Params, ' ');
                           end if;

                           append (Params, Each);
                           was_Blank := False;
                        end if;
                     end loop;

                     for Each of the_Uses
                     loop
                        if Each.Line = Begun
                        then
                           Scope := Each.Scope;
                        end if;
                     end loop;

                     if Scope = ""     -- No member of a class.
                     then
                        return "";
                     end if;

                     return to_String (Scope) & Whole & " (" & to_String (Params) & ")";
                  end;
               end;
            end;
         end;
      end defaulted_Function;


      procedure add_Unshown (Line : in String;   Class : in String)
      --
      -- Of a warning 862 that the interface does not show the Class ahead of an override which
      -- returns it, the header which defines it, where it is not that of the warning.
      --
      is
         the_Place  : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Line);
         Start      : constant String                     := absolute (to_String (the_Place.Filename), to_String (Context.Folder));
         Overrider  : constant String                     := Quoted (Line, "of class", After => " returns a");     -- With its scopes.
         Scopes     : constant String                     := (if Overrider = "" then "" else Overrider & "::");
         Candidates :          Filenames.Vector;
      begin
         if        the_Place.Line = 0
           or else not is_Readable (Start)
         then
            return;
         end if;

         if begins_with (Class, "::")
         then
            Candidates.append (Class (Class'First + 2 .. Class'Last));
         else
            for Each in reverse Scopes'Range     -- The innermost scope first: 'geo::Lens::Glint', 'geo::Glint', 'Glint'.
            loop
               if         Each > Scopes'First
                 and then Scopes (Each - 1 .. Each) = "::"
               then
                  Candidates.append (Scopes (Scopes'First .. Each) & Class);
               end if;
            end loop;

            Candidates.append (Class);
         end if;

         declare
            Header : constant String := defining_Header (Candidates, Start);
         begin
            if         Header /= ""
              and then Header /= Start
            then
               Context.Adjusting.include (Line, (Class   => to_unbounded_String (Class),
                                                 Include => to_unbounded_String (Header)));
            end if;
         end;
      end add_Unshown;


      function Scope_at (Header : in String;   Line : in Positive) return String
      --
      -- The scopes of the declaration of the Header which the Line is within, as
      -- 'boost::asio::detail::', else "".
      --
      is
      begin
         if not Header_Uses.contains (Header)
         then
            Header_Uses.insert (Header, Declaration.Uses (text_File.load (Header)));
         end if;

         declare
            the_Uses : constant Declaration.Use_Vector := Header_Uses (Header);
            Begun    : constant Natural                := Declaration.begun_At (Line, the_Uses);
         begin
            for Each of the_Uses
            loop
               if Each.Line = Begun
               then
                  return to_String (Each.Scope);
               end if;
            end loop;

            return "";
         end;
      end Scope_at;


      procedure add_Declarer (Line : in String;   Name : in String)
      --
      -- Of an error of g++ that a header uses the Name, which is not declared there, the header
      -- which defines it, where it is not that of the error.
      --
      is
         the_Place  : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Line);
         Start      : constant String := (if the_Place.Line = 0 then ""
                                          else absolute (to_String (the_Place.Filename), to_String (Context.Folder)));
         Candidates :          Filenames.Vector;
         Key        :          unbounded_String;


         function is_Reserved return Boolean
         --
         -- Whether a part of the Name is reserved to the compiler and its library, as it begins
         -- with '__', or with '_' and a capital: CUDA's '__forceinline__', which g++ tells does
         -- not name a type, and its 'cooperative_groups::__v1::details::multi_grid::sync', which
         -- no header of a library defines.
         --
         is
            Part : Positive := Name'First;     -- Where the part begins.
         begin
            for Each in Name'Range
            loop
               if Name (Each) = ':'
               then
                  Part := Each + 1;

               elsif     Each = Part
                 and then Name (Each) = '_'
                 and then Each < Name'Last
                 and then Name (Each + 1) in '_' | 'A' .. 'Z'
               then
                  return True;
               end if;
            end loop;

            return False;
         end is_Reserved;

      begin
         if        Start = ""
           or else Start = the_Wrapper
           or else not is_Readable (Start)
           or else ada.Directories.Size (Start) not in 0 .. most_Size
           or else is_Reserved
         then
            return;
         end if;

         if Index (Name, "::") /= 0     -- In the scope which g++ tells.
         then
            Candidates.append (Name);
         else
            declare
               Scopes : constant String := Scope_at (Start, the_Place.Line);
            begin
               for Each in reverse Scopes'Range     -- The innermost scope first: 'boost::asio::detail::socket_base', 'boost::asio::socket_base'.
               loop
                  if         Each > Scopes'First
                    and then Scopes (Each - 1 .. Each) = "::"
                  then
                     Candidates.append (Scopes (Scopes'First .. Each) & Name);
                  end if;
               end loop;

               Candidates.append (Name);
            end;
         end if;

         Key := to_unbounded_String (ada.Directories.containing_Directory (Start));

         for Each of Candidates
         loop
            append (Key, LF & Each);
         end loop;

         if not Declarers.contains (to_String (Key))
         then
            if Natural (Declarers.Length) >= most_Names
            then
               return;
            end if;

            declare
               Header : constant String := defining_Header (Candidates, Start, any_Type => True);
            begin
               Declarers.insert (to_String (Key), (if Header = "" or else Header = Start then ""
                                                   else include_Name (Header)));
            end;
         end if;

         if Declarers (to_String (Key)) /= ""
         then
            Context.Declarers.include (Line, (Class   => to_unbounded_String (Name),
                                              Include => to_unbounded_String (Declarers (to_String (Key)))));
         end if;
      end add_Declarer;


      First   : Positive := Messages'First;
      Last    : Natural;
      is_Here : Boolean  := False;     -- Whether the error to come is of an instance which the wrapper requires, where it is
                                       -- told at the header of the template, as <type_traits>' 'std::is_copy_constructible<T>'
                                       -- of the wrapper's 'swig_ada_copied_or_moved (T&)'; or which a header requires where
                                       -- the wrapper uses what it defines, as the defaulted move constructor of MLIR's
                                       -- 'OperationState', which the wrapper binds, destroys a 'std::unique_ptr<Region>',
                                       -- where g++ tells of no line of the wrapper.
      Required_At : swig4ada_GUI.Message.Place;     -- Of the last 'required from here'.
   begin
      if not Context.is_CPP
      then
         return;
      end if;

      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         declare
            Line    : String renames Messages (First .. Last);
            Class   : constant String := Compiler.incomplete_Type (Line);
            Unshown : constant String := Quoted (Line, "as the interface does not show class", After => " ahead of it");

            function in_Wrapper return Boolean
            is
               the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Line);
            begin
               return         the_Place.Line /= 0
                      and then absolute (to_String (the_Place.Filename), to_String (Context.Folder)) = the_Wrapper;
            end in_Wrapper;

         begin
            if         Unshown /= ""
              and then Index (Line, " Warning 862: ") /= 0
            then
               add_Unshown (Line, Unshown);
            end if;

            if Compiler.unknown_Name (Line) /= ""
            then
               add_Declarer (Line, Compiler.unknown_Name (Line));
            end if;

            if Index (Line, ": error: ") = 0
            then
               if Index (Line, "required from here") /= 0
               then
                  is_Here     := True;
                  Required_At := swig4ada_GUI.Message.Place_of (Line);
               end if;

            elsif Class = ""
            then
               is_Here := False;

            else
               declare
                  Required : constant Boolean := is_Here;
               begin
                  is_Here := False;

                  if in_Wrapper or else Required
                  then
                     if not Looked_up.contains (Class)
                     then
                        declare
                           Start  : constant String := Start_of (Class);
                           Header : constant String := (if Start = "" then "" else defining_Header ([Class], Start));
                        begin
                           Looked_up.insert (Class, (if Header = "" then "" else include_Name (Header)));
                        end;
                     end if;

                     if Looked_up (Class) /= ""
                     then
                        Context.Definitions.include (Line, (Class   => to_unbounded_String (Class),
                                                            Include => to_unbounded_String (Looked_up (Class))));

                     elsif Required     -- By a header, where no header defines it.
                     then
                        declare
                           Function_Name : constant String := defaulted_Function (Required_At);
                        begin
                           if Function_Name /= ""
                           then
                              Context.Defaulted.include (Line, Function_Name);
                           end if;
                        end;
                     end if;
                  end if;
               end;
            end if;
         end;

         First := Last + 2;
      end loop;
   end find_Definitions;



   procedure find_Exporters (Messages : in String;   Context : in out Fix.Context)
   --
   -- Of each function or variable which the libraries lack, as the linker tells, the library of
   -- the folders in which the linker looks, or of those which the libraries give by '-L', which
   -- defines it, as an inline function of the headers may use what a library defines which none
   -- of their names leads to: TensorFlow's grpc, linked with the system's, uses upb's
   -- _upb_UnreachableFailure, which only libupb.a defines, utf8_range_IsValid, of
   -- libutf8_range.so, and the destructor of re2::RE2, of libre2.so. A symbol of C++ is known by
   -- its plain name, as Exports reads it from the library's (plain_Of). A shared library first
   -- (Exports.Exporters), as '-l' takes it where both are, else a static one
   -- (Exports.Archivers); of several, that which defines the most of what the libraries lack,
   -- then that of the shortest name. Only one whose name, less its version and any '_lib',
   -- begins the symbol of C, as 'upb' does '_upb_UnreachableFailure', or is the outermost scope
   -- of that of C++, as 're2' of re2::RE2, as an unrelated library may export a plain name:
   -- graphviz's libgvpr exports 'error', and libmpeg2encpp 'version'; else one which alone
   -- defines it, and defines three or more of what the libraries lack, and half of it at
   -- least, as libOpenCL does clRetainDevice and the others which boost compute's inline
   -- functions call, and LLVM's libllvm_gtest.a the functions of the copy of gtest which
   -- oneDNN has, of another version than the system's libgtest; not libprotobuf-lite, which
   -- defines 65 of the 449 names which TensorFlow's protobuf lacks, as its plain names are
   -- those of the system's protobuf, of another version. Not one which the libraries give
   -- already, as it then does not define the symbol, though the index of hashes may say so.
   --
   is
      use type Filenames.Vector;

      Names   : Header.Name_Set;      -- The plain names of the Symbols,
      Symbols : Name_Maps.Map;        -- each of which the linker tells of, by its plain name.
      Folders : Filenames.Vector;     -- In which '-l' looks, by their real names,
      Given_L : Filenames.Vector;     -- of which those of '-L'.
      Given   : Header.Name_Set;      -- The names of the libraries which the libraries give, as 'xml2' of '-lxml2'.
      First   : Positive := Messages'First;
      Last    : Natural;


      function is_C (Symbol : in String) return Boolean
      is (         Symbol'Length > 0
          and then Symbol (Symbol'First) not in '0' .. '9'
          and then (for all Each of Symbol => Each in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_'));


      function plain_Of (Symbol : in String) return String
      --
      -- That of the Symbol which Exports gives of the library's (Exports.plain_Name): of C, the
      -- Symbol; of C++, as the linker demangles it, its name, less its parameters, the type
      -- which it returns and the arguments of a template, which end the plain part of the
      -- mangled name, and less a last part which is a constructor, a destructor or an operator,
      -- whose mangled name is no plain part either: re2::RE2 of 're2::RE2::~RE2()'. "" of what
      -- no name of a declaration gives, as a table of virtual functions, and of namespace std,
      -- whose mangled name is not plain.
      --
      is
         Name  : constant String  := (if is_C (Symbol) then Symbol else linked_Name (Symbol));
         Angle : constant Natural := Index (Name, "<");
         Whole : constant String  := (if Angle = 0 then Name else Name (Name'First .. Angle - 1));
         Last  : constant Natural := ada.Strings.fixed.Index (Whole, "::", Going => ada.Strings.Backward);
      begin
         if        Whole = ""
           or else begins_with (Whole, "std::")
           or else begins_with (Whole, "__gnu_cxx::")
           or else Index (Whole, " ") /= 0
         then
            return "";
         end if;

         if Last = 0
         then
            return Whole;
         end if;

         declare
            Part  : constant String  := Whole (Last + 2 .. Whole'Last);
            Outer : constant String  := Whole (Whole'First .. Last - 1);
            Ahead : constant Natural := ada.Strings.fixed.Index (Outer, "::", Going => ada.Strings.Backward);
            Class : constant String  := (if Ahead = 0 then Outer else Outer (Ahead + 2 .. Outer'Last));
         begin
            return (if        Part = Class
                      or else begins_with (Part, "~")
                      or else begins_with (Part, "operator") then Outer
                    else                                          Whole);
         end;
      end plain_Of;


      function real_Name (Folder : in String) return String
      is (GNAT.OS_Lib.normalize_Pathname (Folder, resolve_Links => True));


      function library_Name (File : in String) return String
      --
      -- That by which '-l' takes the File, as 'upb' of /usr/lib/libupb.a; else "", as of
      -- libfoo.so.1, which it does not take.
      --
      is
         Simple : constant String := ada.Directories.simple_Name (File);
         Stem   : constant String := (if    ends_with (Simple, ".so") then Simple (Simple'First .. Simple'Last - 3)
                                      elsif ends_with (Simple, ".a")  then Simple (Simple'First .. Simple'Last - 2)
                                      else                                 "");
      begin
         return (if begins_with (Stem, "lib") and then Stem'Length > 3 then Stem (Stem'First + 3 .. Stem'Last)
                                                                       else "");
      end library_Name;


      function is_Named_after (File : in String;   Symbol : in String) return Boolean
      --
      -- Whether the name of the library File, less its version and any '_lib', in small letters,
      -- begins the plain Symbol, less any '_' ahead, in small letters, where a capital, a digit,
      -- a '_' or the end follows it: 'upb' of libupb.a, of _upb_UnreachableFailure, and
      -- 'utf8_range' of libutf8_range_lib.so, of utf8_range_IsValid; or less a 'stub', as of a
      -- stub library of Tcl's, which defines the pointer to the table of the functions of its
      -- library ('itcl' of libitclstub4.3.2.a, of itclStubsPtr, which itcl.h calls each by); or,
      -- where it has scopes, is the outermost of them, as 're2' of re2::RE2, with its digits.
      --
      is
         use ada.Characters.handling;

         Name  : constant String := to_Lower (library_Name (File));
         Last  :          Natural := Name'Last;
         First :          Positive := Symbol'First;
      begin
         while Last >= Name'First and then Name (Last) in '0' .. '9' | '.' | '-' | '_'
         loop
            Last := Last - 1;
         end loop;

         if ends_with (Name (Name'First .. Last), "_lib")
         then
            Last := Last - 4;

         elsif         ends_with (Name (Name'First .. Last), "stub")
               and then ends_with (Symbol, "StubsPtr")
         then
            Last := Last - 4;
         end if;

         while First <= Symbol'Last and then Symbol (First) = '_'
         loop
            First := First + 1;
         end loop;

         declare
            Stem   : constant String  := Name (Name'First .. Last);
            Rest   : constant String  := Symbol (First .. Symbol'Last);
            Next   : constant Natural := Rest'First + Stem'Length;
            Scoped : constant Natural := Index (Symbol, "::");
         begin
            if Scoped /= 0
            then
               declare
                  Scope : constant String := to_Lower (Symbol (Symbol'First .. Scoped - 1));
               begin
                  return Scope = Stem or else Scope = Name;     -- 're2' of libre2.so, whose digit is no version.
               end;
            end if;

            return          Stem'Length >= 2
                   and then begins_with (to_Lower (Rest), Stem)
                   and then (Next > Rest'Last or else Rest (Next) in 'A' .. 'Z' | '0' .. '9' | '_');
         end;
      end is_Named_after;


      function Takeable (Counts : in Exports.Count_Maps.Map) return Exports.Count_Maps.Map
      --
      -- Those of the Counts which '-l' takes, and the libraries do not give.
      --
      is
         Result : Exports.Count_Maps.Map;
      begin
         for Each in Counts.iterate
         loop
            declare
               File : constant String := Exports.Count_Maps.Key (Each);
               Name : constant String := library_Name (File);
            begin
               if         Name /= ""
                 and then not Given.contains (Name)
                 and then Folders.contains (real_Name (ada.Directories.containing_Directory (File)))
               then
                  Result.include (File, Exports.Count_Maps.Element (Each));
               end if;
            end;
         end loop;

         return Result;
      end Takeable;


      function Best (Counts : in Exports.Count_Maps.Map;   of_All : in Exports.Count_Maps.Map) return String
      --
      -- Of the Counts, that which defines the most of all that the libraries lack, by of_All, as
      -- '-l' names it, and of as many, that of the shortest name, as Draft takes one, as of
      -- libutf8_range.so and libutf8_range_lib.so; "" where two are still as good.
      --
      is
         Result : unbounded_String;
         Most   : Natural := 0;
         is_Tie : Boolean := False;
      begin
         for Each in Counts.iterate
         loop
            declare
               File  : constant String  := Exports.Count_Maps.Key (Each);
               Name  : constant String  := "-l" & library_Name (File);
               Count : constant Natural := (if of_All.contains (File) then of_All (File) else 0);
            begin
               if        Count > Most
                 or else (Count = Most and then Name'Length < Length (Result))
               then
                  Most   := Count;
                  Result := to_unbounded_String (Name);
                  is_Tie := False;

               elsif Count = Most and then Name'Length = Length (Result)
               then
                  is_Tie := True;
               end if;
            end;
         end loop;

         return (if is_Tie then "" else to_String (Result));
      end Best;

   begin
      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         declare
            Symbol : constant String := Compiler.missing_Symbol (Messages (First .. Last));
            Plain  : constant String := (if Symbol = "" then "" else plain_Of (Symbol));
         begin
            if Plain /= ""
            then
               Names.include (Plain);
               Symbols.include (Symbol, Plain);
            end if;
         end;

         First := Last + 2;
      end loop;

      if Names.is_Empty
      then
         return;
      end if;

      declare
         Words : constant Filenames.Vector := Compiler.Words_of (to_String (Context.Linked));
      begin
         for Word of Words
         loop
            if begins_with (Word, "-L") and then Word'Length > 2
            then
               Folders.append (real_Name (absolute (Word (Word'First + 2 .. Word'Last), to_String (Context.Folder))));
               Given_L.append (Folders.last_Element);

            elsif begins_with (Word, "-l") and then Word'Length > 2
            then
               Given.include (Word (Word'First + 2 .. Word'Last));

            elsif not begins_with (Word, "-")
            then
               declare
                  Name : constant String := library_Name (Word);
               begin
                  if Name /= ""
                  then
                     Given.include (Name);
                  end if;
               end;
            end if;
         end loop;
      end;

      for Each of Compiler.library_Folders
      loop
         if not Folders.contains (real_Name (Each))
         then
            Folders.append (real_Name (Each));
         end if;
      end loop;

      declare
         Searched   : constant Filenames.Vector       := Compiler.library_Folders & pkg_Config.packaged_Libraries;     -- As Draft asks, as the index is kept for one list of folders.


         function given_Exporters return Exports.Count_Maps.Map
         --
         -- Those of the index, and the shared libraries of the folders of '-L' which it does
         -- not have, each of which defines any of the Names, read one by one, as they are few.
         --
         is
            Result : Exports.Count_Maps.Map := Exports.Exporters (Names, Searched);
            Known  : Filenames.Vector;
         begin
            for Each of Searched
            loop
               Known.append (real_Name (Each));
            end loop;

            for Folder of Given_L
            loop
               if not Known.contains (Folder) and then ada.Directories.Exists (Folder)
               then
                  Known.append (Folder);

                  declare
                     use ada.Directories;

                     Found : Search_Type;
                     File  : Directory_Entry_Type;
                  begin
                     start_Search (Found, Folder, "lib*.so", [Ordinary_File | Special_File => True, Directory => False]);

                     while more_Entries (Found)
                     loop
                        get_next_Entry (Found, File);

                        declare
                           Count : constant Natural := Natural (Exports.Exported (Names, Library => full_Name (File)).Length);
                        begin
                           if Count > 0
                           then
                              Result.include (Folder & "/" & simple_Name (File), Count);
                           end if;
                        end;
                     end loop;

                     end_Search (Found);
                  end;
               end if;
            end loop;

            return Result;
         end given_Exporters;


         all_Shared : constant Exports.Count_Maps.Map := Takeable (given_Exporters);
         all_Static : constant Exports.Count_Maps.Map := Takeable (Exports.Archivers (Names, Folders));

         type Defined_Names is array (Positive range <>) of Header.Name_Set;


         function Defined_by (Counts : in Exports.Count_Maps.Map;   is_Static : in Boolean) return Defined_Names
         --
         -- Of each of the Counts, in their order, those of the Names which it defines, as the
         -- index of hashes may count a name which it does not.
         --
         is
            Result : Defined_Names (1 .. Natural (Counts.Length));
            Next   : Positive := 1;
         begin
            for Each in Counts.iterate
            loop
               Result (Next) := (if is_Static then Header.Name_Sets.intersection (Exports.archived_Names (Exports.Count_Maps.Key (Each)), Names)
                                              else Exports.Exported (Names, Library => Exports.Count_Maps.Key (Each)));
               Next := Next + 1;
            end loop;

            return Result;
         end Defined_by;


         Shared_Names : constant Defined_Names := Defined_by (all_Shared, is_Static => False);
         Static_Names : constant Defined_Names := Defined_by (all_Static, is_Static => True);


         function Defining (Counts : in Exports.Count_Maps.Map;   Defined : in Defined_Names;
                                                                   Name    : in String) return Exports.Count_Maps.Map
         --
         -- Those of the Counts which define the Name and are named after it; else the one which
         -- alone defines it, where it defines three or more of the Names, and half of them at
         -- least.
         --
         is
            Result  : Exports.Count_Maps.Map;
            Definer : Exports.Count_Maps.Map;     -- Each which defines it.
            Next    : Positive := 1;
         begin
            for Each in Counts.iterate
            loop
               if Defined (Next).contains (Name)
               then
                  Definer.include (Exports.Count_Maps.Key (Each), Natural (Defined (Next).Length));

                  if is_Named_after (Exports.Count_Maps.Key (Each), Name)
                  then
                     Result.include (Exports.Count_Maps.Key (Each), Exports.Count_Maps.Element (Each));
                  end if;
               end if;

               Next := Next + 1;
            end loop;

            if         Result.is_Empty
              and then Natural (Definer.Length) = 1
              and then Exports.Count_Maps.Element (Definer.First)     >= 3
              and then Exports.Count_Maps.Element (Definer.First) * 2 >= Natural (Names.Length)
            then
               Result.include (Exports.Count_Maps.Key (Definer.First), Counts (Exports.Count_Maps.Key (Definer.First)));
            end if;

            return Result;
         end Defining;

      begin
         for Each in Symbols.iterate
         loop
            declare
               Name   : constant String                 := Name_Maps.Element (Each);
               Shared : constant Exports.Count_Maps.Map := Defining (all_Shared, Shared_Names, Name);
               Chosen : constant String := (if not Shared.is_Empty then Best (Shared, all_Shared)
                                            else                        Best (Defining (all_Static, Static_Names, Name), all_Static));
            begin
               if Chosen /= ""
               then
                  Context.Exporters.include (Name_Maps.Key (Each), Chosen);
               end if;
            end;
         end loop;
      end;
   end find_Exporters;



   function to_Context (Filename : in String;   Options  : in String;
                                                Messages : in String;
                                                Library  : in String := "";
                                                Linked   : in String := "") return Context
   is
      the_Module : constant Module.item := Module.to_Module (Filename, Options);
      Result     :          Context;
   begin
      Result.Folder  := to_unbounded_String (ada.Directories.containing_Directory (to_String (the_Module.Filename)));
      Result.Folders := the_Module.Folders;
      Result.is_CPP  := the_Module.is_CPP;
      Result.Options := to_unbounded_String (Options);
      Result.Library := to_unbounded_String (Library);
      Result.Linked  := to_unbounded_String (Linked);

      read_Messages    (Messages, Result);
      find_left_Bodies (Messages, Result);
      find_Exporters   (Messages, Result);

      if Result.is_CPP
      then
         find_same_Profiles (Messages, Result);
      end if;

      find_Folders     (Messages, Filename, Result);
      find_Features    (Messages, Filename, Result);

      -- swig4ada is asked whether the '%warnfilter' of a class turns off its warnings only where
      -- the messages have one, as an older one, as its release 1.0.0, gives the 861 of the
      -- constructors in the same words, which the filter does not turn off.
      --
      if        Index (Messages, " Warning 864: ")                                  /= 0
        or else Index (Messages, " Warning 861: Unable to bind the constructors ") /= 0
      then
         Result.class_Filters := Compiler.class_Filters;
      end if;
      find_Definitions (Messages, Filename, the_Module, Result);
      find_Standards   (Messages, Filename, Result);

      if Result.is_CPP
      then
         read_interface_File (to_String (the_Module.Filename), Result);     -- Ahead of the headers, as what it declares hides theirs.
      end if;

      read_Headers (the_Module, Result);
      find_Renamed (Messages, Filename, Result);     -- Only now are the macros of the headers known, which it reads,

      for Each of Result.Expanding     -- as each of these is to be one of them.
      loop
         if Result.Macros.contains (Each)
         then
            add (Each, To => Result.hidden_Names);
         end if;
      end loop;

      -- A name which is not a member of its scope is a type which the compiler does not see where
      -- the headers declare one so, though the wrapper uses it as a type, which read_Messages does
      -- not take (is_Used): boost's is_enum.hpp declares int_convertible in boost::detail only
      -- where BOOST_IS_ENUM is not defined, which intrinsics.hpp defines for gcc, not for swig4ada.
      -- So is one within a scope which is not declared: with '-compiler-macros', swig4ada sees the
      -- 'namespace tt_align_ns { struct a2 ...' which type_with_alignment.hpp has for gcc, which
      -- boost's optional.hpp includes for C++98, as swig4ada reads it, and g++, of C++17, does not.
      -- So too is a class within a class which they declare so, as the types of the headers have
      -- no nested class, and swig4ada binds the nested classes of a class which '%ignore' leaves
      -- out (boost hana's 'make_partial_t::secret' and 'placeholder::secret', which then clash);
      -- and one which they declare without the outer parts of the scope, as a macro may open it,
      -- as MPL's BOOST_MPL_AUX_ADL_BARRIER_NAMESPACE_OPEN does 'namespace mpl_ {', of 'mpl_::na'.
      --
      for Each of Result.member_Names
      loop
         if Result.full_Names.contains (Each)
         then
            add (Each, To => Result.hidden_Names);
         end if;
      end loop;

      for Each in Result.scoped_Names.Iterate
      loop
         declare
            Name  : constant String  := Name_Maps.Key     (Each);
            Inner : constant String  := Name_Maps.Element (Each);
            Scope : constant String  := Name (Name'First .. Name'Last - Inner'Length - 2);
            From  :          Natural := Scope'First;     -- Of the parts of the Scope which are kept.
            Last  :          Natural;
         begin
            Scopes:
            loop
               Last := Inner'Last;

               loop
                  declare
                     Outer : constant String := Scope (From .. Scope'Last);
                  begin
                     if Result.full_Names.contains ((if Outer = "" then "" else Outer & "::") & Inner (Inner'First .. Last))
                     then
                        add (Name, To => Result.hidden_Names);
                        exit Scopes;
                     end if;
                  end;

                  Last := ada.Strings.fixed.Index (Inner (Inner'First .. Last), "::", Going => ada.Strings.Backward);
                  exit when Last = 0;
                  Last := Last - 1;
               end loop;

               exit Scopes when From > Scope'Last;
               From := ada.Strings.fixed.Index (Scope (From .. Scope'Last), "::");
               From := (if From = 0 then Scope'Last + 1 else From + 2);
            end loop Scopes;
         end;
      end loop;

      if Result.is_CPP
      then
         read_Wanted (Messages, Result);
      end if;

      return Result;
   end to_Context;



   -------------
   --- Placement
   --

   type Kind is (library_File,     -- The line includes a file of swig4ada, or imports a module,
                 a_Type,           -- or is the declaration of one,
                 an_Ignore,        -- or is an '%ignore' or a '%warnfilter',
                 a_Header,         -- or includes a header, or an interface file which may,
                 an_Instance,      -- or is a '%template',
                 plain,            -- or is any other code for swig4ada to bind,
                 other,            -- or is none of these,
                 a_Macro);         -- or is to be a '#define' ahead of all the headers, which Kind_of takes for other, as those of a draft go with the header after them.

   subtype added_Kind is Kind
     with static_Predicate => added_Kind in library_File | a_Type | an_Ignore | an_Instance | a_Macro;


   function Kind_of (Line : in String;   Within : in Context) return Kind
   is
      Included : constant String := Module.Name_in (Line, "%include");
      Imported : constant String := Module.Name_in (Line, "%import");


      function is_of_Library (Filename : in String) return Boolean
      is (         ada.Directories.Extension (Filename) in "i" | "swg"
          and then found_File (Filename, to_String (Within.Folder), Within.Folders) = "");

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

      elsif begins_with (Line, "%template")
      then
         return an_Instance;

      elsif        begins_with (Line, "%inline")
           or else begins_with (Line, "%extend")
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

         elsif         begins_with (Line, "%define ")
              and then Index (Line, "%enddef") = 0     -- Not one of a line.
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
                        or else begins_with (Code (Above), "%define ")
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
            line_Kind : constant Kind   := Kind_of (Line, Within);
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

               has_Plain := has_Plain or else line_Kind in plain | an_Instance;

               if         line_Kind in a_Type | an_Ignore
                 and then first_Type = 0
               then
                  first_Type := (if Depth = 0 then Each else Condition);
               end if;

               if         line_Kind in plain | a_Type | an_Instance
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

      if         the_Header  = 0     -- The declarations are in the interface file itself.
        and then the_Kind   /= an_Instance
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

         elsif         plain_Line /= 0
              and then the_Kind   /= an_Instance     -- Which may follow what uses it.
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



   -------------
   --- Instances
   --

   Nowhere : constant Integer := -1;


   type Inclusion is
      record
         Line : Positive;
         File : unbounded_String;     -- As swig4ada finds it, else empty.
      end record;

   package Inclusion_Vectors is new ada.Containers.Vectors (Positive, Inclusion);


   function Inclusions_of (Lines : in Filenames.Vector;   Within : in Context) return Inclusion_Vectors.Vector
   --
   -- Those of the headers, of the Lines of the interface file less its comments, in their order,
   -- found once for all the instances which a fix places, as each looks them through: to find
   -- them again for each took 5 s of a menu of a draft of xla's value_range.h.
   --
   is
      Result : Inclusion_Vectors.Vector;
   begin
      for Each in 1 .. Lines.last_Index
      loop
         if Kind_of (Lines (Each), Within) = a_Header
         then
            declare
               Name : constant String := Module.Name_in (Lines (Each), "%include")
                                       & Module.Name_in (Lines (Each), "%import");
            begin
               Result.append (Inclusion' (Line => Each,
                                          File => to_unbounded_String (found_File (Name, to_String (Within.Folder), Within.Folders))));
            end;
         end if;
      end loop;

      return Result;
   end Inclusions_of;


   function Line_before (the_Instance : in Template.Item;   Before     : in String;
                                                            Inclusions : in Inclusion_Vectors.Vector) return Integer
   --
   -- The line which includes the last of the headers that the instance needs, or 0 when it needs
   -- none. It is Nowhere when that is not ahead of the header which must come Before, as where
   -- one header has both a template and a class which is derived from an instance of it.
   --
   is
      last_Header : Natural := 0;


      function Line_of (Filename : in String) return Natural
      --
      -- Zero when it is included by another interface file.
      --
      is
      begin
         for Each of Inclusions
         loop
            last_Header := Each.Line;

            if Each.File = Filename
            then
               return Each.Line;
            end if;
         end loop;

         return 0;
      end Line_of;


      Result : Natural := 0;

   begin
      for Each of the_Instance.Headers
      loop
         declare
            Line : constant Natural := Line_of (Each);
         begin
            Result := Natural'Max (Result, (if Line = 0 then last_Header else Line));
         end;
      end loop;

      if         Before /= ""
        and then Result >= Line_of (Before)
      then
         return Nowhere;
      end if;

      return Result;
   end Line_before;



   function header_Line (Filename : in String;   Text   : in String;
                                                 Within : in Context) return Natural
   --
   -- That of the Text, of an interface file, which includes or imports the header of the full
   -- Filename, else 0, as where another interface file includes it.
   --
   is
      Lines : constant Filenames.Vector := Lines_of (Header.without_Comments (Text));
   begin
      for Each in 1 .. Lines.last_Index
      loop
         if         Kind_of (Lines (Each), Within) = a_Header
           and then found_File (Module.Name_in (Lines (Each), "%include") & Module.Name_in (Lines (Each), "%import"),
                                to_String (Within.Folder),
                                Within.Folders) = Filename
         then
            return Each;
         end if;
      end loop;

      return 0;
   end header_Line;



   function placed_after (Line : in Positive;   Added     : in String;
                                                are_Bases : in Boolean;
                                                Text      : in String;
                                                Within    : in Context) return Piece
   --
   -- Puts the Added lines with any instances which follow the Line, else in a paragraph of their
   -- own. Those which are bases go ahead of the others, as one of those may be derived from them.
   --
   is
      the_Lines  : constant Filenames.Vector := Lines_of (Text);
      the_Code   : constant Filenames.Vector := Lines_of (Header.without_Comments (Text));
      Next       :          Positive         := Line + 1;


      function is_Instance (Each : in Positive) return Boolean
      is (         Each <= the_Code.last_Index
          and then Kind_of (the_Code (Each), Within) = an_Instance);

   begin
      while         Next <= the_Lines.last_Index
           and then the_Lines (Next) = ""
      loop
         Next := Next + 1;
      end loop;

      if is_Instance (Next)
      then
         while         not are_Bases
              and then is_Instance (Next)
         loop
            Next := Next + 1;
         end loop;

         return (Text => to_unbounded_String ((if Next > the_Lines.last_Index and then Text (Text'Last) /= LF then [LF] else "") & Added),
                 Line => Next);
      end if;

      return (Text => to_unbounded_String (  (if Line = the_Lines.last_Index and then Text (Text'Last) /= LF then [LF] else "")
                                           & LF & Added
                                           & (if Line = the_Lines.last_Index or else the_Lines (Line + 1) = "" then "" else [LF])),
              Line => Line + 1);
   end placed_after;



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



   function Type_in (Line : in String) return String
   --
   -- The 'std::vector<int>' of: %template (int_Vector) std::vector<int>;
   --
   is
      Closer : constant Natural := Index (Line, ")");
      Last   : constant Natural := Index (Line, ";", Going => ada.Strings.Backward);
   begin
      return (if Closer = 0 or else Last < Closer then "" else trim (Line (Closer + 1 .. Last - 1), Blanks, Blanks));
   end Type_in;



   function Name_in (Line : in String) return String
   --
   -- The 'int_Vector' of the same.
   --
   is
      Opener : constant Natural := Index (Line, "(");
      Closer : constant Natural := Index (Line, ")");
   begin
      return (if Opener = 0 or else Closer < Opener then "" else trim (Line (Opener + 1 .. Closer - 1), Blanks, Blanks));
   end Name_in;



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
        or else Declared.contains (to_String (Within.Types (Found).Name))     -- The Name may be without its namespaces.
      then
         return;
      end if;

      Declared.include (to_String (Within.Types (Found).Name));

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



   procedure declare_Handle (Name     : in     String;   Within : in Context;
                                                          Text   : in String;
                             Declared : in out Header.Name_Set;
                             Added    : in out unbounded_String;
                             Whole    : in out Boolean)
   --
   -- Adds the declarations of what the type of the Name is made of, which swig4ada took for a
   -- handle, as the interface file alone declared it, after those of the types which each uses,
   -- as declare_Type does, but those which the headers of the interface file declare themselves,
   -- which swig4ada reads, so that it sees what the type is: of Berkeley DB's db.h, whose
   -- 'typedef u_int32_t db_slice_t;' it read as of a name which nothing declares, as it does not
   -- read glibc's <sys/types.h>, the 'typedef unsigned int __uint32_t;' of bits/types.h and the
   -- 'typedef __uint32_t u_int32_t;' of sys/types.h. Whole is set False where swig4ada would
   -- still know a type by its name alone: one which the headers do not declare in a way which
   -- can be put ahead of them (Type_of), or one which is not a typedef of what has no tag, as a
   -- structure, which Declaration gives without its members.
   --
   is
      Found : constant Natural := Type_of (Name, Within);
   begin
      if Found = 0
      then
         Whole := False;
         return;
      end if;

      declare
         full_Name : constant String := to_String (Within.Types (Found).Name);
         Line      : constant String := to_String (Within.Types (Found).Text);
      begin
         if Declared.contains (full_Name)     -- The Name may be without its namespaces, and a typedef names itself.
         then
            return;
         end if;

         Declared.include (full_Name);

         if        not (begins_with (Line, "typedef ") or else begins_with (Line, "using "))
           or else Index (Line, "struct ") /= 0
           or else Index (Line, "union ")  /= 0
           or else Index (Line, "class ")  /= 0
         then
            Whole := False;
            return;
         end if;

         for Each of Names_in (Line)
         loop
            declare_Handle (Each, Within, Text, Declared, Added, Whole);
         end loop;

         if         not Within.own_Types.contains (full_Name)
           and then not is_There (Line, Text)
         then
            append (Added, Line & LF);
         end if;
      end;
   end declare_Handle;



   package Place_Maps is new ada.Containers.indefinite_ordered_Maps (Natural, String);     -- Lines to add, by the line which they go after.
   subtype Place_Map  is     Place_Maps.Map;


   function linked_Name (Symbol : in String) return String
   --
   -- That by which an '%ignore' leaves out the declaration of the Symbol, which the linker
   -- names, or "" when none does. A name of C++ is demangled, so may have its parameters, the
   -- tags of its ABI ('[abi:cxx11]') and, of an instance of a template, the type which it returns.
   --
   is
      Name : unbounded_String := to_unbounded_String (Symbol);


      function stripped (Prefix : in String) return Boolean
      is
      begin
         if begins_with (to_String (Name), Prefix)
         then
            Delete (Name, 1, Prefix'Length);
            return True;
         end if;

         return False;
      end stripped;


      function Depth_changes (Each : in Character) return Integer
      is (case Each is
             when '(' | '<' =>  1,
             when ')' | '>' => -1,
             when others    =>  0);

   begin
      -- Not the symbol of a declaration, but one which the compiler makes for a class, or one of
      -- the wrapper, which only a fault of swig4ada leaves out.
      --
      if        begins_with (Symbol, "Ada_")
        or else begins_with (Symbol, "ada_")
        or else Symbol = "unbound"     -- Which swig4ada imports a virtual function by that it does not bind, to hold its place.
      then
         return "";
      end if;

      for Each of Filenames.Vector' (["vtable for ", "construction vtable for ", "VTT for ", "typeinfo for ",
                                      "typeinfo name for ", "guard variable for ", "reference temporary "])
      loop
         if begins_with (Symbol, Each)
         then
            return "";
         end if;
      end loop;

      for Each of Filenames.Vector' (["non-virtual thunk to ", "virtual thunk to ", "covariant return thunk to "])
      loop
         exit when stripped (Each);
      end loop;

      if Index (Name, "(anonymous namespace)") /= 0     -- Which no '%ignore' can name.
      then
         return "";
      end if;

      -- What is within the body of a function, as a lambda, by the function: absl's
      -- 'IntegerToString<int>(int)::{lambda(char*, unsigned long)#1}::operator()', whose code
      -- protobuf's headers use, is left out by IntegerToString<int>, as no '%ignore' can name it.
      --
      declare
         Depth  : Natural := 0;
         Opened : Natural := 0;     -- Where the outermost parenthesis opens.
      begin
         for Each in 1 .. Length (Name)
         loop
            case Element (Name, Each) is
               when '(' =>
                  if Depth = 0
                  then
                     Opened := Each;
                  end if;

                  Depth := Depth + 1;

               when ')' =>
                  if Depth > 0
                  then
                     Depth := Depth - 1;

                     if Depth = 0
                     then
                        declare
                           After : Positive := Each + 1;     -- Past the qualifiers of the function, as 'name() const::{lambda()#1}'.
                        begin
                           loop
                              declare
                                 Found : Boolean := False;
                              begin
                                 for Qualifier of Filenames.Vector' ([" const", " volatile", " &&", " &"])
                                 loop
                                    if         After + Qualifier'Length - 1 <= Length (Name)
                                      and then Slice (Name, After, After + Qualifier'Length - 1) = Qualifier
                                    then
                                       After := After + Qualifier'Length;
                                       Found := True;
                                    end if;
                                 end loop;

                                 exit when not Found;
                              end;
                           end loop;

                           if         After + 1 <= Length (Name)
                             and then Slice (Name, After, After + 1) = "::"
                           then
                              Delete (Name, Opened, Length (Name));
                              exit;
                           end if;
                        end;
                     end if;
                  end if;

               when others =>
                  null;
            end case;
         end loop;
      end;

      -- The qualifiers of a function of a class, and then its parameters.
      --
      loop
         declare
            Found : Boolean := False;
         begin
            for Each of Filenames.Vector' ([" const", " volatile", " &&", " &", " noexcept"])
            loop
               if ends_with (to_String (Name), Each)
               then
                  Delete (Name, Length (Name) - Each'Length + 1, Length (Name));
                  Found := True;
               end if;
            end loop;

            exit when not Found;
         end;
      end loop;

      if Length (Name) > 0 and then Element (Name, Length (Name)) = ')'
      then
         declare
            Depth : Integer := 0;
         begin
            for Each in reverse 1 .. Length (Name)
            loop
               Depth := Depth - (case Element (Name, Each) is when ')' => -1, when '(' => 1, when others => 0);

               if Depth = 0
               then
                  Delete (Name, Each, Length (Name));
                  exit;
               end if;
            end loop;
         end;
      end if;

      loop
         declare
            Tag : constant Natural := Index (Name, "[abi:");
         begin
            exit when Tag = 0;
            Delete (Name, Tag, Index (Name, "]", From => Tag));
         end;
      end loop;

      -- The type which an instance of a template returns, ahead of its name, so ahead of the
      -- 'operator' of an operator, whose name may itself have a space, and a '<' which is not of
      -- a template: absl's 'LogMessage& LogMessage::operator<< <int>', whose '%ignore' with the
      -- type stopped swig4ada.
      --
      declare
         Operator : constant Natural := Index (Name, "operator");
         Depth    :          Integer := 0;
         Space    :          Natural := 0;
      begin
         for Each in 1 .. (if Operator = 0 then Length (Name) else Operator - 1)
         loop
            Depth := Depth + Depth_changes (Element (Name, Each));

            if Depth = 0 and then Element (Name, Each) = ' '
            then
               Space := Each;
            end if;
         end loop;

         Delete (Name, 1, Space);
      end;

      -- The arguments of an instance of a template, where they have a type which no declaration
      -- can name, as an enumeration or a class with no name ('._anon_172', '{unnamed type#2}',
      -- '{lambda()#1}'), which stopped swig4ada: absl's Check_LEImpl<int, ...::{unnamed type#2}>,
      -- which protobuf's headers use. So every instance of it goes.
      --
      if         Length (Name) > 0
        and then Element (Name, Length (Name)) = '>'
        and then (Index (Name, "{") /= 0 or else Index (Name, "._anon") /= 0)
      then
         declare
            Depth : Integer := 0;
         begin
            for Each in reverse 1 .. Length (Name)
            loop
               Depth := Depth + (case Element (Name, Each) is when '>' => 1, when '<' => -1, when others => 0);

               if Depth = 0
               then
                  Delete (Name, Each, Length (Name));
                  exit;
               end if;
            end loop;

            while Length (Name) > 0 and then Element (Name, Length (Name)) = ' '     -- As of 'operator<< <...>'.
            loop
               Delete (Name, Length (Name), Length (Name));
            end loop;
         end;
      end if;

      return to_String (Name);
   end linked_Name;



   function all_Linked (Within : in Context) return Filenames.Vector
   --
   -- The libraries which define what the libraries lack (find_Exporters), each once.
   --
   is
      Result : Filenames.Vector;
   begin
      for Each of Within.Exporters
      loop
         Filenames.add (Each, To => Result);
      end loop;

      return Result;
   end all_Linked;



   function linked_Label (Within : in Context) return String
   --
   -- That of the fix which links with all_Linked.
   --
   is
      Linked : constant Filenames.Vector := all_Linked (Within);
      Told   :          unbounded_String;
   begin
      for Each in 1 .. Linked.last_Index
      loop
         append (Told, (if    Each = 1                then ""
                        elsif Each = Linked.last_Index then " and "
                        else                                ", ")
                       & Linked (Each));
      end loop;

      if Natural (Within.Exporters.Length) = 1
      then
         return   "Link with " & to_String (Told) & ", which defines " & Name_Maps.Key (Within.Exporters.First)
                & ", which the libraries lack";
      end if;

      return   "Link with " & to_String (Told) & ", which " & (if Natural (Linked.Length) = 1 then "defines" else "define")
             & " what the libraries lack";
   end linked_Label;



   function with_Linked (Libraries : in String;   the_Fix : in Item) return String
   is
      Words  : constant Filenames.Vector := Compiler.Words_of (Libraries);
      Result :          unbounded_String := to_unbounded_String (trim (Libraries, ada.Strings.Right));
   begin
      for Each of the_Fix.Linked
      loop
         if not Words.contains (Each)
         then
            Result := (if Result = "" then to_unbounded_String (Each) else Result & " " & Each);
         end if;
      end loop;

      return (if the_Fix.Linked.is_Empty then Libraries else to_String (Result));
   end with_Linked;



   function Fixes_for (Message : in String;   Within : in Context;
                                              Text   : in String) return Vector
   is
      Result : Vector;


      procedure add (Label : in String;   Files     : in String    := "";
                                          Types     : in String    := "";
                                          Macros    : in String    := "";
                                          Ignores   : in String    := "";
                                          Instances : in Place_Map := [];
                                          Bases     : in Place_Map := [];
                                          Standard  : in String    := "";
                                          Platform  : in Boolean          := False;
                                          Folder    : in String           := "";
                                          Defined   : in Filenames.Vector := [];
                                          Code      : in String           := "";
                                          Ahead     : in Boolean          := False;
                                          Undefined : in String           := "";
                                          Linked    : in Filenames.Vector := [];
                                          Removed   : in Filenames.Vector := [])
      --
      -- A heading of the Types or of the Instances has a blank line below it, as with '-comments'
      -- swig4ada would else give it to the first of them, as the comment of its declaration in
      -- the specs; those of the Macros and the Undefined head no declaration.
      --
      -- Each is of whole lines, but the Standard, the Platform, the Folder and the Defined, which
      -- are options, the Linked, which are libraries, and the Removed, which are files. The Code goes in the first block of code, as an '#include' does, and the
      -- Undefined, '#undef SWIG', ahead of the headers, as the Macros do. The Code goes there
      -- after the last '#include', else, where it is to come Ahead, before the first.
      --
      is
         the_Fix : Item := (Label    => to_unbounded_String (Label),
                            Standard => to_unbounded_String (Standard),
                            Platform => Platform,
                            Folder   => to_unbounded_String (Folder),
                            Defined  => Defined,
                            Linked   => Linked,
                            Removed  => Removed,
                            others   => <>);


         procedure add (the_Piece : in Piece)
         is
            Cursor : Positive := 1;
         begin
            while         Cursor <= the_Fix.Pieces.last_Index
                 and then the_Fix.Pieces (Cursor).Line >= the_Piece.Line
            loop
               Cursor := Cursor + 1;
            end loop;

            the_Fix.Pieces.insert (Before => Cursor, New_Item => the_Piece);
         end add;


         procedure add (Added : in String;   the_Kind : in added_Kind;
                                             Comment  : in String := "")
         is
         begin
            if Added /= ""
            then
               add (placed (Added, the_Kind, Comment, Text, Within));
            end if;
         end add;


         procedure add (Instances : in Place_Map;   are_Bases : in Boolean)
         is
         begin
            for Each in Instances.iterate
            loop
               if Place_Maps.Key (Each) = 0
               then
                  add (Place_Maps.Element (Each), an_Instance, Comment => "// The instances of templates which the headers use." & LF & LF);
               else
                  add (placed_after (Place_Maps.Key (Each), Place_Maps.Element (Each), are_Bases, Text, Within));
               end if;
            end loop;
         end add;

      begin
         add (Instances, are_Bases => False);
         add (Bases,     are_Bases => True);      -- These come first.

         add (Ignores, an_Ignore);     -- Of those which go before the same line, the last to be added comes first.
         add (Types,   a_Type,         Comment => "// Types which the headers use before they declare them, or without doing so." & LF & LF);
         add (Macros,  a_Macro,        Comment =>   "// swig4ada defines no macro of a compiler, so the headers would stop it at an #error without" & LF
                                                  & "// these of the platform, as gcc defines them."                                                & LF);
         add (Undefined, a_Macro,      Comment =>   "// swig4ada defines SWIG, which the compiler of the wrapper does not, and the headers stop" & LF
                                                  & "// it at an #error where it is defined, so it is to read them as the compiler does."      & LF);
         add (Files,   library_File);

         if Code /= ""
         then
            declare
               the_Place : constant Module.Place_in_Code := Module.code_Place (Text);
            begin
               add (Piece' (Text => to_unbounded_String (if the_Place.in_Block then Code
                                                                              else "%{" & LF & Code & "%}" & LF),
                            Line => (if Ahead then the_Place.first_Line else the_Place.Line)));
            end;
         end if;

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


      the_Handle : unbounded_String;     -- What the fix of the Message's own type adds.


      procedure add_Handle (Name : in String)
      --
      -- The declarations which show swig4ada what the type of the Name is, which it took for a
      -- handle, and the wrapper's check finds is none, where they show all of it.
      --
      is
         Declared : Header.Name_Set;
         Added    : unbounded_String;
         Whole    : Boolean := True;
      begin
         declare_Handle (Name, Within, Text, Declared, Added, Whole);

         if         Whole
           and then Added /= ""
         then
            the_Handle := Added;

            declare
               Lines : constant Filenames.Vector := Lines_of (to_String (Added));
               Count : constant Natural          := Natural (Lines.Length) - 1;
            begin
               add (Label =>   "Add " & Lines.last_Element
                             & (if    Count = 0 then ""
                                elsif Count = 1 then " and the type which it uses"
                                else                 " and the" & Count'Image & " types which it uses")
                             & ", so that swig4ada knows what " & Name & " is, which it took for a handle",
                    Types => to_String (Added));
            end;
         end if;
      end add_Handle;


      procedure add_all_Handles
      --
      -- As one fix, those of each type which the wrapper's checks find is no handle, or which
      -- swig4ada warns that it took for one, where that adds more than the fix of the Message's
      -- own.
      --
      is
         the_Types : unbounded_String;
         Declared  : Header.Name_Set;
         Count     : Natural := 0;

         Total     : constant Natural := Natural (Within.handle_Types.Length);
      begin
         for Each of Within.handle_Types
         loop
            declare
               Seen  : Header.Name_Set := Declared;
               Mine  : unbounded_String;
               Whole : Boolean         := True;
            begin
               declare_Handle (Each, Within, Text, Seen, Mine, Whole);

               if Whole     -- As that of another may have shown it already.
               then
                  append (the_Types, Mine);
                  Declared := Seen;
                  Count    := Count + 1;
               end if;
            end;
         end loop;

         if         Count     > 1
           and then the_Types /= ""
           and then the_Types /= the_Handle     -- As where each of them is made of the same.
         then
            add (Label =>   "Add the declarations of "
                          & (if Count = Total then "all" & Total'Image
                                              else trim (Count'Image, ada.Strings.Left) & " of the" & Total'Image)
                          & " types which swig4ada took for handles, as nothing showed it what they are",
                 Types => to_String (the_Types));
         end if;
      end add_all_Handles;


      function is_Shown (Name : in String) return Boolean
      --
      -- Whether declarations of the headers can show swig4ada what the type of the Name is, which
      -- it took for a handle.
      --
      is
         Declared : Header.Name_Set;
         Added    : unbounded_String;
         Whole    : Boolean := True;
      begin
         declare_Handle (Name, Within, Text, Declared, Added, Whole);
         return Whole;
      end is_Shown;


      the_Member : unbounded_String;     -- The '%ignore' of the Message's own member.


      function held_Line (the_Use : in String) return String
      --
      -- The '%ignore' of the member which the Use names, by its class, else by its name alone,
      -- where the interface file has the first already, as SWIG knows a member of a structure
      -- which only a typedef names, which has no tag, by its name alone (held_Member), and the
      -- wrapper of C++ names such a structure by the typedef.
      --
      is
         Member : constant String  := Within.held_Members (the_Use);
         Scope  : constant Natural := Index (Member, "::", Going => ada.Strings.Backward);
         Whole  : constant String  := "%ignore " & Member & ';';
      begin
         return (if   Scope = 0 or else not is_There (Whole, Text) then Whole
                 else "%ignore " & Member (Scope + 2 .. Member'Last) & ';');
      end held_Line;


      procedure add_Member (the_Use : in String)
      --
      -- An '%ignore' of the member which the Use names, as the binding names it, where the
      -- wrapper's check finds that its type is no handle, though swig4ada took it for one, and no
      -- declaration can show it what the type is, as it is a class, or a typedef of one: grpc's
      -- 'Shard::shard_mu', of the 'absl::Mutex' of a header which it does not read, and php's
      -- 'align' of 'zend_random_bytes_insecure_state', of C11's 'max_align_t'. Ada reaches such a
      -- member by the address which a function of the wrapper gives, as a pointer to an address,
      -- so swig4ada checks it, and stops the wrapper, though its class is one which C++ alone
      -- makes an object of, as its layout is not known.
      --
      is
      begin
         if Within.held_Members.contains (the_Use)
         then
            declare
               Line : constant String := held_Line (the_Use);
            begin
               if not is_There (Line, Text)
               then
                  the_Member := to_unbounded_String (Line);
                  add (Label   =>   "Add " & Line & " (swig4ada took its " & Within.held_Types (the_Use)
                                  & " for a handle, and only the header which defines that could show it what it is"
                                  & (if   Index (Line, "::") /= 0 then ")"
                                     else "; SWIG knows a member of a structure which only a typedef names by its name alone, so every such name is left out)"),
                       Ignores => Line & LF);
               end if;
            end;
         end if;
      end add_Member;


      procedure add_all_Members
      --
      -- As one fix, the '%ignore' of each such member, where that adds more than the Message's own.
      --
      is
         Ignores : unbounded_String;
         Count   : Natural := 0;
         Shown   : Header.Name_Set;     -- The types which declarations can show, of those looked at,
         Hidden  : Header.Name_Set;     -- and those which they can not.
      begin
         for Each in Within.held_Members.Iterate
         loop
            declare
               Kind : constant String := Within.held_Types (Name_Maps.Key (Each));
               Line : constant String := held_Line (Name_Maps.Key (Each));
            begin
               if not (Shown.contains (Kind) or else Hidden.contains (Kind))
               then
                  if is_Shown (Kind)
                  then
                     Shown.insert (Kind);
                  else
                     Hidden.insert (Kind);
                  end if;
               end if;

               if         Hidden.contains (Kind)
                 and then not is_There (Line, Text)
                 and then Index (Ignores, Line & LF) = 0
               then
                  append (Ignores, Line & LF);
                  Count := Count + 1;
               end if;
            end;
         end loop;

         if         Count > 1
           or else (Count = 1 and then the_Member = "")
         then
            add (Label   =>   "Leave out "
                            & (if Count = 1 then "the member" else "all" & Count'Image & " members")
                            & " of types which swig4ada took for handles, and which only their headers could show it",
                 Ignores => to_String (Ignores));
         end if;
      end add_all_Members;


      procedure add_Ignore (Name : in String)
      is
         -- For a function of a class it is the message alone which is turned off, so that the
         -- function is bound once what it lacks is made. And swig4ada before 2026-12-12 took a
         -- class which ignores a virtual function that its base class leaves to it for abstract,
         -- so that Ada could not make an object of it. Not every message tells that it is virtual.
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
            Source     : constant String  := text_File.load (Filename);
            Subject    : constant String  := Declaration.Subject (Source, Name   => unbound_Name,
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


      procedure add_Instances (the_Wanted : in Wanted_Vector;   of_All : in Boolean  := False;
                                                                Least  : in Positive := 1)
      --
      -- Names those which the interface file does not, when there are the Least of them. The
      -- label tells how many they are when they are of_All, and what is added when not.
      --
      is
         the_Lines      : constant Filenames.Vector          := Lines_of (Header.without_Comments (Text));
         the_Inclusions : constant Inclusion_Vectors.Vector := Inclusions_of (the_Lines, Within);

         the_Keys   : Header.Name_Set;      -- Those which have a name.
         the_Names  : Header.Name_Set;      -- In lower case.
         the_Files  : unbounded_String;
         the_Places : Place_Map;
         the_Bases  : Place_Map;
         last_Line  : unbounded_String;
         Count      : Natural := 0;


         function Label return String
         is
            Total : constant Natural := Natural (the_Wanted.Length);
         begin
            if of_All
            then
               return   "Name "
                      & (if Count = Total
                         then (if Total = 1 then "the template instance" else "all" & Total'Image & " template instances")
                         else trim (Count'Image, ada.Strings.Left) & " of the" & Total'Image & " template instances")
                      & " which " & (if Total = 1 then "is" else "are") & " not known";

            elsif last_Line /= ""
            then
               return "Add " & to_String (last_Line);

            else
               return "Add " & Lines_of (to_String (the_Files)).last_Element;
            end if;
         end Label;


         procedure read_Names
         is
            use type Filenames.Vector;

            all_Lines : constant Filenames.Vector := the_Lines & Within.module_Names;
         begin
            for Each of all_Lines
            loop
               if begins_with (Each, "%template")
               then
                  the_Names.include (ada.Characters.handling.to_Lower (Name_in (Each)));

                  for Key of to_Wanted (Type_in (Each), Within => Within)
                  loop
                     the_Keys.include (to_String (Key.Key));
                  end loop;
               end if;
            end loop;
         end read_Names;


         function free_Name (the_Instance : in Template.Item) return String
         is
            Name  : constant String := to_String (the_Instance.Name);
            Count :          Positive := 2;


            function is_Free (Name : in String) return Boolean
            is (         not the_Names.contains (ada.Characters.handling.to_Lower (Name))
                and then (        not Template.has (Within.the_Table, Name)
                          or else (the_Instance.is_Typedef and then Name = the_Instance.Name)));

         begin
            if is_Free (Name)
            then
               return Name;

            elsif is_Free (to_String (the_Instance.long_Name))
            then
               return to_String (the_Instance.long_Name);
            end if;

            while not is_Free (Name & "_" & trim (Count'Image, ada.Strings.Left))
            loop
               Count := Count + 1;
            end loop;

            return Name & "_" & trim (Count'Image, ada.Strings.Left);
         end free_Name;


         procedure add_File (Name : in String)
         is
            Line : constant String := "%include <" & Name & ">";
         begin
            if         not the_Lines.contains (Line)
              and then Index (the_Files, Line & LF) = 0
            then
               append (the_Files, Line & LF);
            end if;
         end add_File;


         procedure add (the_Instance : in Template.Item;   Before : in     String;
                                                           To     : in out Place_Map)
         is
            Key   : constant String  := to_String (the_Instance.Key);
            Place : constant Natural := Line_before (the_Instance, Before, the_Inclusions);
         begin
            if the_Keys.contains (Key)
            then
               return;
            end if;

            the_Keys.include (Key);

            for Each of the_Instance.Files
            loop
               add_File (Each);
            end loop;

            if the_Instance.Text /= ""
            then
               declare
                  Name : constant String := free_Name (the_Instance);
                  Line : constant String := "%template (" & Name & ") " & to_String (the_Instance.Text) & ";";
               begin
                  the_Names .include (ada.Characters.handling.to_Lower (Name));
                  To       .include (Place, (if To.contains (Place) then To (Place) else "") & Line & LF);

                  last_Line := to_unbounded_String (Line);
               end;
            end if;
         end add;

      begin
         read_Names;

         for Each of the_Wanted
         loop
            declare
               Before       : constant String  := to_String (Each.Before);
               prior_Length : constant Natural := Length (the_Files) + Natural (the_Keys.Length);
            begin
               if (for all the_Instance of Each.Instances => Line_before (the_Instance, Before, the_Inclusions) /= Nowhere)
               then
                  for the_Instance of Each.Instances
                  loop
                     if Each.is_Base
                     then   add (the_Instance, Before, To => the_Bases);
                     else   add (the_Instance, Before, To => the_Places);
                     end if;
                  end loop;
               end if;

               if Length (the_Files) + Natural (the_Keys.Length) > prior_Length
               then
                  Count := Count + 1;
               end if;
            end;
         end loop;

         if         Count >= Least
           and then (the_Files /= "" or else not the_Places.is_Empty or else not the_Bases.is_Empty)
         then
            add (Label     => Label,
                 Files     => to_String (the_Files),
                 Instances => the_Places,
                 Bases     => the_Bases);
         end if;
      end add_Instances;


      procedure add_String_typedef
      --
      -- Where a library has strings of its own, with an allocator which may be that of 'std::string'.
      --
      is
         Type_Name : constant String := Quoted (Message, ", as its type",           After => " is an instance of a template")
                                      & Quoted (Message, "Unable to bind the type", After => ", which is not known");
         Name      : constant String := (if Type_Name = "" then "" else Template.standard_String (Type_Name, "", Within.the_Table));
         Line      : unbounded_String;
         First     : Positive := Name'First;
         Colons    : Natural;
         Depth     : Natural  := 0;
      begin
         if Name = ""
         then
            return;
         end if;

         loop
            Colons := Index (Name, "::", From => First);
            exit when Colons = 0;

            append (Line, "namespace " & Name (First .. Colons - 1) & " { ");
            First := Colons + 2;
            Depth := Depth  + 1;
         end loop;

         append (Line, "typedef std::string " & Name (First .. Name'Last) & ";");
         append (Line, String' (Depth * " }"));

         if not is_There (to_String (Line), Text)
         then
            add (Label => "Add " & to_String (Line),
                 Files => (if is_There ("%include <std_string.i>", Text) then "" else "%include <std_string.i>" & LF),
                 Types => to_String (Line) & "     // So long as its allocator is that of std::string." & LF);
         end if;
      end add_String_typedef;


      procedure add_all_Instances
      is
         Own : constant Wanted_Vector := Wanted_by (Message, Within);
      begin
         add_String_typedef;

         for Each of Own
         loop
            add_Instances ([Each]);
         end loop;

         add_Instances (Within.the_Wanted,
                        of_All => True,
                        Least  => (if Result.is_Empty then 1 else 2));
      end add_all_Instances;


      procedure add_Cleared (Filename : in String;   Line : in Positive)
      is
         -- swig4ada's own standard of the language is C++98, or C90, and it defines no macro of
         -- a compiler but where it is given '-platform-macros', so the '#error' of the Line of a
         -- header may stop it where a later standard, as abseil's "C++ versions less than C++17
         -- are not supported", or a macro of the platform, as Qt's "Unable to determine byte
         -- order!", would pass it over. The least such standard is given in the options, or
         -- '-platform-macros', where swig4ada knows it (Compiler.swig_platform_Macros), or those
         -- macros, as gcc defines them (Compiler.platform_Macros), ahead of the headers, as a
         -- draft has them: of those which the header tests, the fewest which clear the '#error'
         -- (Header.clearing_Macros). The header is read with the macros which may be defined
         -- ahead of it, as swig4ada first comes to it (Module.Macros_before), as the interface
         -- file is now. Ahead of these, an '#error' which swig4ada sees as it defines SWIG of
         -- itself, as protobuf's arena.h has '#ifdef SWIG' '#error "You cannot SWIG proto
         -- headers"', is cleared by undefining SWIG ahead of the headers, as a draft does, as
         -- the compiler of the wrapper does not define it.
         --
         function defined_In (File : in String) return Header.Name_Set
         is (Header.defined_Names (text_File.load (File)));

         procedure Macros_before is new Module.Macros_before (Names_in => defined_In);

         the_Text : constant String := text_File.load (Filename);
         Ahead    : Header.Known_Macros;
         Found    : Boolean;


         function is_Unseen (Ahead : in Header.Known_Macros) return Boolean
         --
         -- Whether swig4ada does not see the Line with the Ahead.
         --
         is
            Parts : constant Header.Unseen_Lines := Header.unseen_Parts (the_Text, Within.is_CPP, Ahead);
         begin
            return Line in Parts'Range and then Parts (Line).Part /= 0;
         end is_Unseen;

      begin
         Macros_before (Text, Filename, to_String (Within.Folder), to_String (Within.Options), to_String (Within.Library), Found, Ahead);

         if is_Unseen (Ahead)     -- So the header is not read as swig4ada read it.
         then
            return;
         end if;

         if not Ahead.Undefined.contains ("SWIG")
         then
            declare
               Unset : Header.Known_Macros := Ahead;
            begin
               Unset.Undefined.include ("SWIG");

               if is_Unseen (Unset)
               then
                  add (Label     => "Undefine SWIG ahead of the headers, as the compiler of the wrapper does not define it, after which swig4ada does not see this #error",
                       Undefined => "#undef SWIG" & LF);
               end if;
            end;
         end if;

         declare
            Current : constant Natural             := (if Within.is_CPP then Ahead.CPP_Version else Ahead.C_Version);
            Before  : constant Header.Known_Macros := Module.option_Macros (to_String (Within.Options));
         begin
            for Each of Module.Standards_of (Within.is_CPP)
            loop
               if Each.Version > Current
               then
                  declare
                     -- With the macros which swig4ada defines otherwise under it, as '__cpp_if_constexpr' of C++17.
                     --
                     Later : constant Header.Known_Macros := Module.under_Standard (Ahead,
                                                                                     Before,
                                                                                     Module.option_Macros (  to_String (Within.Options)
                                                                                                           & " " & Module.Option_of (Each, Within.is_CPP)),
                                                                                     Within.is_CPP);
                  begin
                     if is_Unseen (Later)
                     then
                        add (Label    =>   "Generate with " & Module.Option_of (Each, Within.is_CPP)
                                         & ", under which swig4ada does not see this #error",
                             Standard => Module.Option_of (Each, Within.is_CPP));
                        exit;
                     end if;
                  end;
               end if;
            end loop;
         end;

         if Ahead.Predefined.is_Empty     -- As where the options have no '-platform-macros'.
         then
            declare
               Platform    : constant Header.Definition_Map := Module.option_Macros (to_String (Within.Options) & " -platform-macros").Predefined;     -- Under the language and the standard of the options.
               on_Platform :          Header.Known_Macros   := Ahead;
            begin
               for Each in Platform.iterate
               loop
                  if not Ahead.Names.contains (Header.Definition_Maps.Key (Each))     -- As where the options or the interface file define it.
                  then
                     on_Platform.Predefined.include (Header.Definition_Maps.Key (Each), Header.Definition_Maps.Element (Each));
                     on_Platform.Names     .include (Header.Definition_Maps.Key (Each));
                  end if;
               end loop;

               if         not Platform.is_Empty
                 and then is_Unseen (on_Platform)
               then
                  add (Label    => "Generate with -platform-macros, which defines gcc's macros of the platform, under which swig4ada does not see this #error",
                       Platform => True);
               end if;
            end;
         end if;

         declare
            Platform : constant Header.Definition_Map := Compiler.platform_Macros;
            Tested   : Header.Name_Set;
            Chosen   : Header.Name_Set;
            Added    : unbounded_String;
            Names    : unbounded_String;
            Defined  : constant Header.Name_Set := Header.defined_Names (Header.without_Comments (Text));     -- By '#define' or '%define', anywhere.
         begin
            for Each of Header.to_Header (the_Text).tested_Names
            loop
               if         Platform.contains (Each)
                 and then not Ahead.Names.contains (Each)     -- As the interface file may define it.
               then
                  Tested.include (Each);
               end if;
            end loop;

            Chosen := Header.clearing_Macros (the_Text, Within.is_CPP, Ahead,
                                              Macros     => Platform,
                                              Candidates => Tested,
                                              Given      => Header.Name_Sets.empty_Set,
                                              At_Line    => Line);

            for Each of Header.with_Bodies (Chosen, Platform)
            loop
               if not Defined.contains (Each)     -- Else it would be redefined.
               then
                  append (Added, Module.define_Line (Platform (Each)) & LF);
               end if;
            end loop;

            for Each of Chosen
            loop
               append (Names, (if Names = "" then "" else ", ") & Each);
            end loop;

            if Added /= ""
            then
               add (Label  => "Define " & to_String (Names) & " ahead of the headers, as gcc does",
                    Macros => to_String (Added));
            end if;
         end;
      end add_Cleared;


      procedure add_Missing (Name : in String;   Why : in String := "")
      is
         -- What a library does not have must be left out, so it is ignored, even when it is a
         -- function of a class: to turn its message off would leave the binding unable to link.
         -- So must what the wrapper uses but the compiler does not see declared, as swig4ada
         -- sees a part of a header which the compiler does not: it defines no macro of a
         -- compiler, so reads gc's GC_noop1, declared where '__GNUC__' is not defined, and does
         -- not follow an include, so reads glx.h's glXSwapIntervalMESA, declared where its
         -- include of glxext.h has not defined GLX_MESA_swap_control.
         --
         Line : constant String := "%ignore " & Name & ';';
      begin
         if         Name /= ""
           and then not is_There (Line, Text)
         then
            add (Label   => "Add " & Line & Why,
                 Ignores => Line & LF);
         end if;
      end add_Missing;


      procedure add_all_Missing (Names : in Filenames.Vector;   Kind : in String;
                                                                One  : in String)
      --
      -- An '%ignore' of each of the Names, as one fix, so as one edit, which one undo takes
      -- back, where there is more of them than the fix of the Message adds. The Kind tells what
      -- they are, as 'functions and variables which the libraries lack', and One what one is,
      -- as where the Message is of a symbol which nothing is offered for ('vtable for C').
      --
      is
         Present : constant Filenames.Vector := Lines_of (Header.without_Comments (Text));
         Total   : constant Natural          := Natural (Names.Length);
         Ignores :          unbounded_String;
         Count   :          Natural          := 0;
      begin
         for Each of Names
         loop
            declare
               Line : constant String := "%ignore " & Each & ';';
            begin
               if not Present.contains (Line)
               then
                  append (Ignores, Line & LF);
                  Count := Count + 1;
               end if;
            end;
         end loop;

         if Count > (if Result.is_Empty then 0 else 1)
         then
            add (Label   =>   "Leave out "
                            & (if    Total = 1     then "the " & One
                               elsif Count = Total then "all" & Total'Image & " " & Kind
                               else                     trim (Count'Image, ada.Strings.Left) & " of the" & Total'Image & " " & Kind),
                 Ignores => to_String (Ignores));
         end if;
      end add_all_Missing;


      procedure add_Renames
      --
      -- Of a function which swig4ada leaves out, as Ada can not tell it from another of its name,
      -- a '%rename' which binds it by a name of its own, of the name with '_2', or the least
      -- number which the interface file does not give another in its scope: xla's shape.h
      -- declares 'void ToProto (ShapeProto& proto) const' beside 'ShapeProto ToProto () const',
      -- whose result Ada is given through a parameter, as it is of a class which C++ constructs,
      -- so that the two are one profile (swig4ada's round 20, reply 14, section 2). It names the
      -- function as the header declares it (Declaration.Subject), with the default arguments of its
      -- parameters, as SWIG renames the forms which these make only so: xla's hlo_module.h
      -- declares 'HloModuleProto ToProto (HloProtoOptions options = HloProtoOptions()) const',
      -- of which a '%rename' without its default renamed but the form of one parameter. Then,
      -- where there are more such, a '%rename' of each, as one, as the window has each warning
      -- apart. Not of a constructor, which a rename leaves 'construct', nor of a function which
      -- the interface file renames already. It is not sure, as its name is made up, so sure_Fix
      -- does not take it.
      --
      is
         most_Size : constant := 2 ** 21;     -- Of a header which is read, as a larger one may take seconds.

         Plain     : constant String           := Header.without_Comments (Text);
         Present   : constant Filenames.Vector := Lines_of (Plain);
         Renamings :          Filenames.Vector;  -- Each '%rename' which binds such a function, in the order of their warnings.
         Loaded    :          Name_Maps.Map;     -- The text of each header read, by its full name.
         Own       :          unbounded_String;  -- The '%rename' of the Message.


         procedure look_up (the_Warning : in     String;   the_Subject : out unbounded_String;
                                                           the_Name    : out unbounded_String)
         --
         -- The function of the_Warning, as an '%ignore' or a '%rename' names it, with its name
         -- as the header has it, else "": 'xla::Shape::ToProto () const' and 'ToProto'.
         --
         is
            the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (the_Warning);
            Filename  : constant String                     := absolute (to_String (the_Place.Filename), to_String (Within.Folder));
            Quoted_as : constant String                     := (if Quoted (the_Warning, "Unable to bind the function") /= ""
                                                                then Quoted (the_Warning, "Unable to bind the function")
                                                                else Quoted (the_Warning, "Unable to bind the virtual function"));
         begin
            the_Subject := null_unbounded_String;
            the_Name    := null_unbounded_String;

            if        Quoted_as in "" | "construct"     -- A constructor, which a '%rename' leaves 'construct'.
              or else the_Place.Line = 0
              or else not is_Readable (Filename)
              or else ada.Directories.Size (Filename) not in 0 .. most_Size
            then
               return;
            end if;

            if not Loaded.contains (Filename)
            then
               Loaded.insert (Filename, text_File.load (Filename));
            end if;

            declare
               Source : constant String           := Loaded (Filename);
               Names  : constant Filenames.Vector := [Quoted_as, (if begins_with (Quoted_as, "the_")     -- As swig4ada names 'at' and the like, which are reserved words of Ada.
                                                                  then Quoted_as (Quoted_as'First + 4 .. Quoted_as'Last)
                                                                  else "")];
            begin
               for Each of Names
               loop
                  if Each /= ""
                  then
                     declare
                        Found : constant String := Declaration.Subject (Source, Name   => Each,
                                                                                Line   => the_Place.Line,
                                                                                is_CPP => True);
                     begin
                        if Index (Found, " (") /= 0     -- That of a function.
                        then
                           the_Subject := to_unbounded_String (Found);
                           the_Name    := to_unbounded_String (Each);
                           return;
                        end if;
                     end;
                  end if;
               end loop;
            end;
         end look_up;


         function is_Renamed (Subject : in String) return Boolean
         --
         -- Whether a '%rename' of the interface file names the function of the Subject, so that
         -- it acts on it already, or does not as the user would have it.
         --
         is (for some Each of Present => begins_with (trim (Each, ada.Strings.Both), "%rename")
                                     and then ends_with (trim (Each, ada.Strings.Both), ") " & Subject & ";"));


         function is_Taken (the_Name : in String;   Scope : in String) return Boolean
         --
         -- Whether the interface file, or a '%rename' so far, gives the_Name to a function of
         -- the Scope ('xla::Shape::', or '::').
         --
         is
            Given : constant String := "%rename (" & the_Name & ") " & Scope;
         begin
            return         Index (Plain, Given) /= 0
                   or else (for some Each of Renamings => Index (Each, Given) /= 0);
         end is_Taken;

      begin
         for Each of Within.same_Profiles
         loop
            declare
               Subject : unbounded_String;
               Name    : unbounded_String;
               Line    : unbounded_String;
            begin
               look_up (Each, Subject, Name);

               if         Subject /= ""
                 and then not is_Renamed (to_String (Subject))
               then
                  for Other of Renamings     -- As of a class which forwards the function of another by its 'operator->'.
                  loop
                     if Index (Other, ") " & to_String (Subject) & ";") /= 0
                     then
                        Line := to_unbounded_String (Other);
                     end if;
                  end loop;

                  if Line = ""
                  then
                     declare
                        the_Subject : constant String := to_String (Subject);
                        the_Name    : constant String := to_String (Name);
                        Scope       : constant String := the_Subject (the_Subject'First .. Index (the_Subject, " (") - the_Name'Length - 1);
                        Base        : constant String := (if ends_with (the_Name, "_") then the_Name else the_Name & "_");
                        Number      :          Positive := 2;
                     begin
                        while is_Taken (Base & trim (Number'Image, ada.Strings.Left), Scope)
                        loop
                           Number := Number + 1;
                        end loop;

                        Line := to_unbounded_String ("%rename (" & Base & trim (Number'Image, ada.Strings.Left) & ") " & the_Subject & ";");
                        Renamings.append (to_String (Line));
                     end;
                  end if;

                  if Each = Message
                  then
                     Own := Line;
                  end if;
               end if;
            end;
         end loop;

         if Own /= ""
         then
            add (Label   => "Add " & to_String (Own) & " (which binds it by a name of its own)",
                 Ignores => to_String (Own) & LF);
         end if;

         if Natural (Renamings.Length) > (if Own = "" then 0 else 1)
         then
            declare
               Lines : unbounded_String;
            begin
               for Each of Renamings
               loop
                  append (Lines, Each & LF);
               end loop;

               add (Label   =>   "Rename "
                               & (if Natural (Renamings.Length) = 1 then "the function which Ada can not tell from another of its name"
                                                          else "all" & Renamings.Length'Image & " functions which Ada can not tell from another of their name"),
                    Ignores => to_String (Lines));
            end;
         end if;
      end add_Renames;


      Operator  : constant String  := Quoted (Message, "Can't wrap", After => " unless renamed");
      of_Values : constant Boolean := Index (Message, " Warning 863: ") /= 0;     -- It is a value which is not known, not a type.
      of_Bases  : constant Boolean :=         Index (Message, "which no type of Ada replaces")         /= 0     -- It is of a base class which is known,
                                      or else Index (Message, "multiple inheritance is not supported") /= 0;    -- or which is ignored as Ada has one parent.
      Warned    : constant String  := (if    Index (Message, " Warning 864: ")                                  /= 0 then "864"     -- Of a class, which a '%warnfilter' of it turns off,
                                       elsif Index (Message, " Warning 861: Unable to bind the constructors ") /= 0 then "861"     -- as of its constructors,
                                       else  "");
      of_Class  : constant String  := Template.to_CPP (Quoted (Message, (if Warned = "864" then "derived from class"              -- named as C++ writes it, 'geo::Odd<int>'
                                                                                            else "the constructors of class")));    -- for the 'geo::Odd<(int)>' of the core.
      Missing   : constant String  := Compiler.missing_Symbol (Message);         -- That which a library does not have,
      Declared  : constant String  := Compiler.undeclared_Name (Message,                                                -- or which the compiler does not see declared,
                                                                in_Header => Within.Expanding.contains (Place_of (Message)));     -- as where the wrapper expands a macro of a header,
      Hidden    : constant String  := (if    Declared /= ""                   then Declared
                                       elsif Within.Scoped.contains (Message) then Within.Scoped (Message)     -- as within a scope which it does not see,
                                       else  "");
      Stopped   : constant Boolean :=         Index (Message, ": Error: CPP #error ")       /= 0     -- An '#error' of a header,
                                      or else Index (Message, ": Warning 205: CPP #error ") /= 0;    -- or one which '-cpperraswarn' passes.

   begin
      if         Within.feature_Users.contains (Message)     -- A function which a header calls, which the C library declares only with a macro of its features,
        and then (        not Within.Features.is_Empty
                  or else not Within.Expanding.contains (Place_of (Message)))     -- but where the wrapper calls it by a macro of a header.
      then
         if not Within.Features.is_Empty
         then
            declare
               Given : unbounded_String;
            begin
               for Each in 1 .. Within.Features.last_Index
               loop
                  append (Given, (if    Each = 1                         then ""
                                  elsif Each = Within.Features.last_Index then " and "
                                  else                                         ", ")
                                 & Within.Features (Each));
               end loop;

               add (Label   =>   "Generate with " & to_String (Given) & ", which the headers define for the C library, too late, "
                               & "as the wrapper includes its headers ahead of theirs",
                    Defined => Within.Features);
            end;
         end if;

         return Result;
      end if;

      if Within.Renaming.contains (Message)     -- A call of the wrapper which a macro of the headers makes a call of another function.
      then
         declare
            Name : constant String := Within.Renaming (Message);
         begin
            if Index (Text, "#undef " & Name & LF) = 0
            then
               add (Label =>   "Add #undef " & Name & " to the code, after the headers, whose macro of it calls "
                             & Within.Reached (Message) & ", whose parameters are not those of its declaration",
                    Code  => "#undef " & Name & LF);
            end if;
         end;

         return Result;
      end if;

      if Within.Standards.contains (Message)     -- A name of the C or C++ library which a header uses without including its header.
      then
         declare
            Name    : constant String := to_String (Within.Standards (Message).Class);
            Include : constant String := to_String (Within.Standards (Message).Include);
         begin
            if not Module.code_Place (Text).Hashed.contains (Include (Include'First + 1 .. Include'Last - 1))
            then
               add (Label =>   "Add #include " & Include & " to the code, ahead of the headers, which use " & Name
                             & " without including it",
                    Code  => "#include " & Include & LF,
                    Ahead => True);
            end if;
         end;

         return Result;
      end if;

      if Within.Definitions.contains (Message)     -- A class which the wrapper uses whole, which the headers but declare.
      then
         declare
            Class   : constant String := to_String (Within.Definitions (Message).Class);
            Include : constant String := to_String (Within.Definitions (Message).Include);
         begin
            if not Module.code_Place (Text).Hashed.contains (Include (Include'First + 1 .. Include'Last - 1))
            then
               add (Label =>   "Add #include " & Include & " to the code, which defines " & Class
                             & ", which the headers but declare, and the wrapper uses whole",
                    Code  => "#include " & Include & LF);
            end if;
         end;

         return Result;
      end if;

      if Within.Declarers.contains (Message)     -- A name which a header of C++ uses without including the header of its library which defines it.
      then
         declare
            Name    : constant String := to_String (Within.Declarers (Message).Class);
            Include : constant String := to_String (Within.Declarers (Message).Include);
         begin
            if not Module.code_Place (Text).Hashed.contains (Include (Include'First + 1 .. Include'Last - 1))
            then
               add (Label =>   "Add #include " & Include & " to the code, ahead of the headers, which use " & Name
                             & " without including its header",
                    Code  => "#include " & Include & LF,
                    Ahead => True);
            end if;
         end;

         return Result;
      end if;

      if Handle_of (Message) /= ""     -- A type which swig4ada took for a handle, which the wrapper's check finds is none, or which it warns of.
      then
         declare
            Name    : constant String  := Handle_of (Message);
            Filter  : constant String  := "%warnfilter (865) " & Name & ';';
            Checked : constant Boolean := Compiler.handle_Type (Message) /= "";
            Shown   : constant Boolean := is_Shown (Name);
         begin
            add_Handle (Name);

            if         Checked
              and then not Shown     -- Where nothing else mends it, its member is left out.
            then
               add_Member (Compiler.handle_Use (Message));
            end if;

            if         not Checked     -- As it warns of a type which is a handle too.
              and then not is_There (Filter, Text)
            then
               add (Label   => "Add " & Filter & " ahead of the headers, where " & Name & " is a handle of the size of an address, as swig4ada takes it to be",
                    Ignores => Filter & LF);
            end if;

            add_all_Handles;

            if         Checked
              and then not Shown     -- As Fix all takes the last fix of each message, that of the declarations of the types which they show.
            then
               add_all_Members;
            end if;
         end;

         return Result;
      end if;

      if Within.Defaulted.contains (Message)     -- A function which C++ is to define by a class which no header defines.
      then
         add_Missing (Within.Defaulted (Message), Why =>   " (its definition, which C++ makes, needs " & Compiler.incomplete_Type (Message)
                                                         & ", which no header of the library defines)");
         return Result;
      end if;

      if Within.Adjusting.contains (Message)     -- A class which the interface does not show ahead of an override which returns it.
      then
         declare
            Class     : constant String                     := to_String (Within.Adjusting (Message).Class);
            Defining  : constant String                     := to_String (Within.Adjusting (Message).Include);
            the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Message);
            Warned    : constant String                     := absolute (to_String (the_Place.Filename), to_String (Within.Folder));
            Ahead_of  : constant Natural                    := header_Line (Warned, Text, Within);
            Name      : constant String                     := Module.include_Name (Defining, to_String (Within.Folder),
                                                                                              to_String (Within.Options));
            Line      : constant String                     := "%import """ & Name & '"';
         begin
            -- Not where the interface file includes the header already, after, as swig4ada reads
            -- a file once, so that an '%import' ahead would leave out what that binds.
            --
            if         Ahead_of /= 0
              and then header_Line (Defining, Text, Within) = 0
            then
               add (Label =>   "Add " & Line & " ahead of " & ada.Directories.simple_Name (Warned) & ", which defines " & Class
                             & ", so that swig4ada knows its bases, and the place of "
                             & Quoted (Message, "The virtual function", After => " of class") & " among the virtual functions of "
                             & Quoted (Message, "of class", After => " returns a"));

               Result (Result.last_Index).Pieces.append (Piece' (Text => to_unbounded_String (Line & LF),
                                                                 Line => Ahead_of));
               return Result;
            end if;
         end;
      end if;

      if Compiler.left_Body (Message) /= ""     -- A body which an earlier run left beside a spec which allows none.
      then
         declare
            Left     : constant String := absolute (Compiler.left_Body (Message), to_String (Within.Folder));
            Existing : Filenames.Vector;     -- Of the bodies so left, those which are there still, as one may have been removed since.
         begin
            for Each of Within.left_Bodies
            loop
               if ada.Directories.exists (Each)
               then
                  Existing.append (Each);
               end if;
            end loop;

            if Existing.contains (Left)
            then
               add (Label   =>   "Remove " & ada.Directories.simple_Name (Left)
                               & ", a body which an earlier run of swig4ada wrote, as its spec now allows none",
                    Removed => [Left]);

               if Natural (Existing.Length) > 1
               then
                  add (Label   =>   "Remove all" & Existing.Length'Image
                                  & " bodies which an earlier run of swig4ada wrote, as their specs now allow none",
                       Removed => Existing);
               end if;
            end if;
         end;

         return Result;
      end if;

      if Within.found_Folders.contains (Message)     -- A header which the compiler does not find, which the library's tree has.
      then
         declare
            Folder : constant String := Within.found_Folders (Message);
         begin
            if Module.with_Folder (to_String (Within.Options), Folder) /= to_String (Within.Options)
            then
               add (Label  =>   "Generate with -I" & Folder & ", the folder of the library's tree which has "
                              & Compiler.missing_Header (Message),
                    Folder => Folder);
            end if;
         end;

         return Result;
      end if;

      if Stopped
      then
         declare
            the_Place : constant swig4ada_GUI.Message.Place := swig4ada_GUI.Message.Place_of (Message);
            Filename  : constant String                     := absolute (to_String (the_Place.Filename), to_String (Within.Folder));
         begin
            if         the_Place.Line /= 0
              and then not Module.is_Interface (Filename)     -- Not swig4ada's own.
              and then is_Readable (Filename)
            then
               add_Cleared (Filename, the_Place.Line);
            end if;
         end;

         return Result;
      end if;

      if Missing /= ""
      then
         if Within.Exporters.contains (Missing)     -- A library of the linker's folders defines it, which may define more.
         then
            add (Label  => "Link with " & Within.Exporters (Missing) & ", which defines " & Missing & ", which the libraries lack",
                 Linked => [Within.Exporters (Missing)]);

            if Natural (Within.Exporters.Length) > 1
            then
               add (Label  => linked_Label (Within),
                    Linked => all_Linked (Within));
            end if;
         end if;

         add_Missing (linked_Name (Missing));

         if Within.Users.contains (Message)     -- That of an inline function of a header, whose code the wrapper has.
         then
            declare
               Linked : constant String := linked_Name (Missing);
            begin
               add_Missing (Within.Users (Message), Why => " (its code uses " & (if Linked = "" then Missing else Linked) & ", which the libraries lack)");
            end;
         end if;

         add_all_Missing (Within.missing_Names, (if Within.Users.is_Empty then "functions and variables which the libraries lack"
                                                                          else "functions and variables which the libraries lack, or whose code uses what they lack"),
                                                One => "function or variable which the libraries lack");
         return Result;
      end if;

      if Hidden /= ""     -- Where it is that of a declaration, else of a type or of the wrapper's own, which nothing is offered for.
      then
         declare
            Expanded : constant String := (if Within.Expanding.contains (Place_of (Message)) then Within.Expanding (Place_of (Message))
                                                                                             else "");
         begin
            if Within.hidden_Names.contains (Hidden)
            then
               add_Missing (Hidden);

            elsif         Expanded /= ""     -- What the wrapper has by a macro whose expansion uses it.
                 and then Within.hidden_Names.contains (Expanded)
            then
               add_Missing (Expanded, Why => " (its macro uses " & Hidden & ")");
            end if;

            if        Within.hidden_Names.contains (Hidden)
              or else Within.hidden_Names.contains (Expanded)
            then
               add_all_Missing (Within.hidden_Names, "declarations which the compiler of the wrapper does not see",
                                                     One => "declaration which the compiler of the wrapper does not see");
            end if;
         end;

         return Result;
      end if;

      --  A warning of a class which swig4ada turns off by a '%warnfilter' of the class, since 352cecb8, the class which
      --  it names: its 864 of a virtual function which C++ may call still by the table of a base which no type of Ada
      --  replaces, where a type of Ada overrides it, one filter for all of the functions of the class, and its 861 of
      --  the constructors which a pure such function loses. That of the 861 turns off too each 861 which swig4ada gives
      --  as it binds the members of the class, as of a move constructor which gives way to the copy constructor (not
      --  one of a type which is not known, which it gives later), so the label says so; that of the 864 its 864 of a
      --  'ret' typemap of a member function too, which is given only where the interface file has one. The other 864,
      --  of a 'ret' typemap of a function, names no class, and is offered nothing. Nothing in an interface file mends
      --  either, so it is offered where the binding is to be used without what they tell of, as the filter of a warning
      --  865 is; not by Fix all, as it but hides what Ada loses (swig4ada's round 20, replies 34 and 35). Only where
      --  swig4ada turns it off so (Compiler.class_Filters), as its release 1.0.0 gives that 861 in the same words, which
      --  the filter does not turn off.
      --
      if Warned /= ""
      then
         declare
            Filter : constant String := "%warnfilter (" & Warned & ") " & of_Class & ';';
         begin
            if         of_Class /= ""
              and then Within.class_Filters.contains (Warned)     -- Where swig4ada turns it off so.
              and then not is_There (Filter, Text)
            then
               add (Label   =>   "Add " & Filter & " ahead of the headers, "
                               & (if Warned = "864" then "which turns off each warning 864 of " & of_Class & ", where no type of Ada is to override the functions which they tell of"
                                                    else   "where Ada is to make no " & of_Class & ", nor derive a type from it (it may turn off too "
                                                         & "an 861 of a member of the class, which swig4ada gives as it binds them)"),
                    Ignores => Filter & LF);
            end if;
         end;

         return Result;
      end if;

      if         Index (Message, "not known") /= 0
        and then not of_Values
      then
         add_Type (unknown_Type (Message));
         add_all_Types;
      end if;

      --  An instance of a template which is not known, as SWIG's warning 401 tells of a base class ("Nothing known about
      --  base class"), and swig4ada's of a type. Not of a base class which is known, as no instance mends it: that of a
      --  virtual function which C++ calls by the table of a base which no type of Ada replaces (swig4ada's warning 864,
      --  whose reason may be a class "declared and not defined", and its 861 of the constructors which that loses), or
      --  a base which is ignored, as Ada has but one parent (its warning 862).
      --
      if         Within.is_CPP
        and then not of_Values
        and then not of_Bases
        and then (        Index (Message, "not known")        /= 0
                  or else Index (Message, "not defined")      /= 0
                  or else Index (Message, "base class")       /= 0
                  or else Index (Message, "using %template.") /= 0)
      then
         add_all_Instances;
      end if;

      if         Within.is_CPP
        and then Within.same_Profiles.contains (Message)     -- A function which Ada can not tell from another of its name.
      then
         add_Renames;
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




   function sure_Fix (Messages : in String;   Within : in Context;
                                              Text   : in String) return Item
   is
      Result : Item;
      Labels : Filenames.Vector;     -- Of the fixes taken, each once.
      First  : Positive := Messages'First;
      Last   : Natural;


      procedure take (the_Fix : in Fix.Item)
      --
      -- Its Pieces, but those which have been taken, as of the fix of all that the libraries
      -- lack, which each of their messages has, each where it goes among the others, the last
      -- place first, as all are of the same Text. A fix which adds no piece but those is passed
      -- over, as is its Label.
      --
      is
      begin
         if         the_Fix.Standard = ""
           and then not the_Fix.Platform
           and then the_Fix.Folder = ""
           and then the_Fix.Defined.is_Empty
           and then the_Fix.Linked.is_Empty
           and then not the_Fix.Pieces.is_Empty
           and then (for all Each of the_Fix.Pieces => Result.Pieces.contains (Each))
         then
            return;
         end if;

         for Each of the_Fix.Pieces
         loop
            if not Result.Pieces.contains (Each)
            then
               declare
                  Cursor : Positive := 1;
               begin
                  while      Cursor <= Result.Pieces.last_Index
                    and then Result.Pieces (Cursor).Line >= Each.Line
                  loop
                     Cursor := Cursor + 1;
                  end loop;

                  Result.Pieces.insert (Before => Cursor, New_Item => Each);
               end;
            end if;
         end loop;

         if Result.Standard = ""
         then
            Result.Standard := the_Fix.Standard;
         end if;

         Result.Platform := Result.Platform or else the_Fix.Platform;

         if Result.Folder = ""     -- As the compiler stops at the first header which it does not find.
         then
            Result.Folder := the_Fix.Folder;
         end if;

         for Each of the_Fix.Defined
         loop
            Filenames.add (Each, To => Result.Defined);
         end loop;

         for Each of the_Fix.Linked
         loop
            Filenames.add (Each, To => Result.Linked);
         end loop;

         for Each of the_Fix.Removed
         loop
            Filenames.add (Each, To => Result.Removed);
         end loop;

         if not Labels.contains (to_String (the_Fix.Label))
         then
            Labels.append (to_String (the_Fix.Label));
         end if;
      end take;

   begin
      if not Within.Exporters.is_Empty     -- Alone, rather than to leave out what the libraries lack, as it may define more of it.
      then
         take ((Label  => to_unbounded_String (linked_Label (Within)),
                Linked => all_Linked (Within),
                others => <>));
      end if;

      while First <= Messages'Last
      loop
         Last := Index (Messages, [1 => LF], From => First);
         Last := (if Last = 0 then Messages'Last else Last - 1);

         declare
            the_Message : constant String  := Messages (First .. Last);
            Stopped     : constant Boolean :=         Index (the_Message, ": Error: CPP #error ")       /= 0
                                             or else Index (the_Message, ": Warning 205: CPP #error ") /= 0;
            Left_out    : constant Boolean :=        (Compiler.missing_Symbol (the_Message) /= "" and then Within.Exporters.is_Empty)
                                             or else Compiler.undeclared_Name  (the_Message) /= ""
                                             or else Compiler.undeclared_Scope (the_Message) /= ""      -- Of a class within it (Context.Scoped).
                                             or else Compiler.left_Body        (the_Message) /= ""      -- A body which an earlier run left,
                                             or else Compiler.handle_Type      (the_Message) /= "";     -- or a type which swig4ada took for a handle.
            Lost        : constant Boolean :=         Within.found_Folders.contains (the_Message)
                                             or else Within.feature_Users.contains (the_Message)
                                             or else Within.Definitions  .contains (the_Message)
                                             or else Within.Defaulted    .contains (the_Message)
                                             or else Within.Standards    .contains (the_Message)
                                             or else Within.Declarers    .contains (the_Message)
                                             or else Within.Renaming     .contains (the_Message);
         begin
            if Stopped or else Left_out or else Lost
            then
               declare
                  Fixes : constant Vector := Fixes_for (the_Message, Within, Text);
               begin
                  if not Fixes.is_Empty
                  then
                     take (if Stopped or else Lost then Fixes.first_Element     -- That of a standard, else of '-platform-macros', where there is one; or of the folder, or the like.
                                                   else Fixes.last_Element);    -- That of all which are left out, where there is more than its own.
                  end if;
               end;

            elsif undefined_Type (the_Message) /= ""     -- swig4ada's warning 865, of which the declarations of the headers, which show all of the type, can not be wrong,
            then
               for Each of reverse Fixes_for (the_Message, Within, Text)
               loop
                  if (for all Piece of Each.Pieces => Index (to_String (Piece.Text), "%warnfilter") = 0)     -- but to turn it off may be, as the type may be no handle.
                  then
                     take (Each);     -- That of all such types, where there are more than its own.
                     exit;
                  end if;
               end loop;
            end if;
         end;

         First := Last + 2;
      end loop;

      for Each of Labels
      loop
         append (Result.Label, (if Result.Label = "" then "" else [1 => LF]) & Each);
      end loop;

      return Result;
   end sure_Fix;


end swig4ada_GUI.Fix;
