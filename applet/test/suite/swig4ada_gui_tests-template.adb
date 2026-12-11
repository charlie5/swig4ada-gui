with
     swig4ada_GUI.Declaration,
     swig4ada_GUI.Template,

     ada.Characters.latin_1,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Template
is
   use
        Ahven,
        swig4ada_GUI.Template,

        ada.Characters.latin_1,
        ada.Strings.unbounded;


   procedure check (Actual : in String;   Expected : in String)
   is
   begin
      assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
   end check;



   function to_Table (Code : in String) return Table
   --
   -- That of a header which has the Code.
   --
   is
   begin
      return Result : Table
      do
         add ("foo.h", swig4ada_GUI.Declaration.Names (Code), To => Result);
      end return;
   end to_Table;



   the_Types : constant String :=   "namespace foo {"                                & LF
                                  & "struct Bar {int i;};"                           & LF
                                  & "class Late;"                                    & LF
                                  & "enum Colour {Red};"                             & LF
                                  & "typedef std::vector<Bar> Bars;"                 & LF
                                  & "typedef std::string Label;"                     & LF
                                  & "typedef unsigned int Count;"                    & LF
                                  & "template <class T> class Pool {"                & LF
                                  & "   struct Node {T value;};"                     & LF
                                  & "};"                                             & LF
                                  & "template <class T> class Early;"                & LF
                                  & "class Outer {"                                  & LF
                                  & "   struct Inner {int i;};"                      & LF
                                  & "   typedef std::map<int, Bar> Table;"           & LF
                                  & "};"                                             & LF
                                  & "}"                                              & LF;


   function Image (Text : in String;   Scope  : in String := "foo::";
                                       Code   : in String := the_Types) return String
   --
   -- Each instance as 'Name = Text', with a '|' after it.
   --
   is
      Result : unbounded_String;
   begin
      for Each of to_Instances (Text, Scope, to_Table (Code))
      loop
         append (Result, Each.Name & " = " & Each.Text & '|');
      end loop;

      return to_String (Result);
   end Image;



   procedure Instances_Test
   is
   begin
      check (Image ("std::vector<int>"),                          "int_Vector = std::vector<int>|");
      check (Image ("std::vector< unsigned int >"),               "unsigned_int_Vector = std::vector<unsigned int>|");
      check (Image ("std::vector<std::string>"),                  "string_Vector = std::vector<std::string>|");
      check (Image ("std::vector<Bar>"),                          "Bar_Vector = std::vector<foo::Bar>|");
      check (Image ("std::vector<const Bar *>"),                  "const_Bar_Pointer_Vector = std::vector<const foo::Bar*>|");
      check (Image ("std::vector<Bar const*>"),                   "const_Bar_Pointer_Vector = std::vector<const foo::Bar*>|");
      check (Image ("const std::vector<Colour> &"),               "Colour_Vector = std::vector<foo::Colour>|");
      check (Image ("std::map<std::string, Outer::Inner>"),       "string_Inner_Map = std::map<std::string, foo::Outer::Inner>|");
      check (Image ("std::shared_ptr<Bar>"),                      "Bar_shared = std::shared_ptr<foo::Bar>|");
      check (Image ("std::unique_ptr<Bar>"),                      "Bar_owner = std::unique_ptr<foo::Bar>|");
      check (Image ("std::function<int (Bar &, bool)>"),          "Bar_bool_to_int_Function = std::function<int (foo::Bar&, bool)>|");
      check (Image ("std::function<void ()>"),                    "Function = std::function<void ()>|");
      check (Image ("Pool<Bar>"),                                 "Bar_Pool = foo::Pool<foo::Bar>|");
      check (Image ("Pool<10>"),                                  "n10_Pool = foo::Pool<10>|");
      check (Image ("vector<string>", Code => "", Scope => ""),   "string_Vector = std::vector<std::string>|");     -- As when the header is 'using namespace std'.

      -- Those which an instance is made of are ahead of it.
      --
      check (Image ("std::vector<std::pair<int, Bar> >"),
               "int_Bar_Pair = std::pair<int, foo::Bar>|"
             & "int_Bar_Pair_Vector = std::vector<std::pair<int, foo::Bar> >|");

      check (Image ("int"),                                       "");
      check (Image ("Bar"),                                       "");
      check (Image ("std::string"),                               "");
   end Instances_Test;



   procedure Typedefs_Test
   is
   begin
      check (Image ("Bars"),                        "Bars = std::vector<foo::Bar>|");
      check (Image ("foo::Bars", Scope => ""),      "Bars = std::vector<foo::Bar>|");
      check (Image ("Outer::Table"),                "int_Bar_Map = std::map<int, foo::Bar>|");                    -- Other classes may have a 'Table'.
      check (Image ("std::vector<Label>"),          "string_Vector = std::vector<std::string>|");
      check (Image ("std::vector<Count>"),          "Count_Vector = std::vector<foo::Count>|");
      check (Image ("std::vector<Bars>"),           "Bars = std::vector<foo::Bar>|Bars_Vector = std::vector<foo::Bars>|");

      -- The keys are alike when the types are.
      --
      check (to_String (to_Instances ("std::vector<Count>",        "foo::", to_Table (the_Types)) (1).Key), "std::vector<unsigned int>");
      check (to_String (to_Instances ("std::vector<unsigned int>", "",      to_Table (the_Types)) (1).Key), "std::vector<unsigned int>");

      -- A name is given but when it is of one typedef alone.
      --
      check (Image ("Ints",    Scope => "", Code => "typedef std::vector<int> Ints;"),                                              "Ints = std::vector<int>|");
      check (Image ("a::Ints", Scope => "", Code => "namespace a {typedef std::vector<int> Ints;} class Ints {};"),                  "int_Vector = std::vector<int>|");
      check (Image ("a::Ints", Scope => "", Code => "namespace a {typedef std::vector<int> Ints;} namespace b {class Ints {};}"),    "int_Vector = std::vector<int>|");

      check (Image ("A", Code => "typedef std::vector<B> A; typedef std::vector<A> B;", Scope => ""), "");
   end Typedefs_Test;



   procedure Needs_Test
   --
   -- The files which an instance needs.
   --
   is
      function Files (Text : in String) return String
      is
         Result : unbounded_String;
      begin
         for Each of to_Instances (Text, "foo::", to_Table (the_Types)).last_Element.Files
         loop
            append (Result, Each & '|');
         end loop;

         return to_String (Result);
      end Files;


      function Headers (Text : in String) return Natural
      is (Natural (to_Instances (Text, "foo::", to_Table (the_Types)).last_Element.Headers.Length));

   begin
      check (Files ("std::vector<int>"),                                      "std_vector.i|");
      check (Files ("std::map<std::string, std::vector<std::wstring> >"),     "std_map.i|std_string.i|std_vector.i|std_wstring.i|");
      check (Files ("Pool<int>"),                                             "");

      assert (Headers ("std::vector<int>")   = 0,   "A vector of integers needs no header ... failed !");
      assert (Headers ("std::vector<Label>") = 0,   "A vector of strings needs no header ... failed !");
      assert (Headers ("std::vector<Bar>")   = 1,   "A vector of a class needs its header ... failed !");
      assert (Headers ("Pool<int>")          = 1,   "A template needs its header ... failed !");

      -- Where a library file is all that is needed, there is nothing to be named.
      --
      check (Image ("std::basic_string<wchar_t>"),                            " = |");
      check (Files ("std::basic_string<wchar_t>"),                            "std_wstring.i|");
      check (Files ("std::basic_ostream<char, std::char_traits<char> >"),     "std_iostream.i|");
   end Needs_Test;



   procedure unfit_Test
   --
   -- Those which SWIG or the compiler would not take.
   --
   is
   begin
      check (Image ("std::vector<Late>"),                    "");                                                        -- It is declared, but not defined,
      check (Image ("std::vector<Late*>"),                   "Late_Pointer_Vector = std::vector<foo::Late*>|");          -- which is enough for a pointer.
      check (Image ("std::vector<Missing>"),                 "");
      check (Image ("std::vector<other::Bar>"),              "");
      check (Image ("std::unordered_map<int, int>"),         "");                                                        -- Swig4ada has no file for it.
      check (Image ("Early<int>"),                           "");
      check (Image ("Missing<int>"),                         "");
      check (Image ("Pool<sizeof(Bar)>"),                    "");
      check (Image ("Pool<Pool>"),                           "");
      check (Image ("std::vector<Pool<int>::Node>"),         "");
      check (Image ("std::vector<T>", Scope => "foo::Pool::"), "");
      check (Image ("std::vector<Bar>", Scope => "foo::Pool::"), "");

      check (Image (""),                                     "");
      check (Image ("*"),                                    "");
      check (Image ("std::vector<"),                         "");
      check (Image ("std::vector<>"),                        "");
      check (Image ("<int>"),                                "");
   end unfit_Test;



   procedure several_Headers_Test
   is
      the_Table : Table;


      function Last (Text : in String) return String
      is
         Found : constant Vector := to_Instances (Text, "", the_Table);
      begin
         return (if Found.is_Empty
                 then ""
                 else to_String (Found.last_Element.Text) & " of " & Found.last_Element.Headers.last_Element);
      end Last;


      function Names (Code : in String) return swig4ada_GUI.Declaration.Name_Vector
                      renames swig4ada_GUI.Declaration.Names;
   begin
      add ("first.h",    Names ("namespace a { class Foo; class Bar {int i;}; class Own {int i;}; }"),   To => the_Table);
      add ("second.h",   Names ("namespace a { class Foo {int i;}; class Bar; }"),                       To => the_Table);
      add ("third.h",    Names ("namespace b { class Bar {int i;}; }"),                                  To => the_Table);

      check (Last ("std::vector<a::Foo>"),   "std::vector<a::Foo> of second.h");     -- The header which defines it, not one which declares it.
      check (Last ("std::vector<a::Bar>"),   "std::vector<a::Bar> of first.h");

      check (Last ("std::vector<Own>"),      "std::vector<a::Own> of first.h");
      check (Last ("std::vector<Bar>"),      "");                                    -- Which it is of the two is not known.
   end several_Headers_Test;



   procedure Copies_Test
   --
   -- A container copies its elements.
   --
   is
      function can_hold (Code : in String) return Boolean
      is (Image ("std::vector<Foo>", Scope => "", Code => Code) /= "");


      procedure check_Copied (Code : in String;   Expected : in Boolean := True)
      is
      begin
         assert (can_hold (Code) = Expected,
                 "A vector can " & (if Expected then "" else "not ") & "hold: " & Code & " ... failed !");
      end check_Copied;

   begin
      check_Copied ("class Foo {public: Foo (); int i;};");
      check_Copied ("class Foo {public: Foo (const Foo& other); Foo& operator= (const Foo& other);};");
      check_Copied ("class Foo {public: Foo (const Foo&); Foo (Foo&&); Foo& operator= (const Foo&);};");
      check_Copied ("class Foo {const char *name; static const int Size = 1; void set (int& i);};");
      check_Copied ("class Foo {std::shared_ptr<int> i;};");
      check_Copied ("class Foo {std::unique_ptr<int> i; public: Foo (const Foo& other); Foo& operator= (const Foo&);};");

      check_Copied ("class Foo {public: Foo (const Foo&) = delete;};",                                         False);
      check_Copied ("class Foo {public: Foo& operator= (const Foo&) = delete;};",                              False);
      check_Copied ("class Foo {Foo (const Foo&); public: Foo ();};",                                          False);     -- Private.
      check_Copied ("struct Foo {int i; private: Foo& operator= (const Foo&);};",                              False);
      check_Copied ("class Foo {public: Foo (Foo&& other);};",                                                 False);
      check_Copied ("class Foo {std::unique_ptr<int> i;};",                                                    False);
      check_Copied ("class Foo {std::unique_ptr<int> i; public: Foo (const Foo& other);};",                    False);
      check_Copied ("class Foo {const int i;};",                                                               False);
      check_Copied ("class Foo {int& i;};",                                                                    False);
      check_Copied ("class Bar {public: Bar (Bar&&);}; class Foo {int i; Bar bar;};",                          False);
      check_Copied ("class Bar {public: Bar (Bar&&);}; class Foo : public Bar {};",                            False);

      check (Image ("Pool<Foo>", Scope => "", Code => "template <class T> class Pool {}; class Foo {Foo (const Foo&);};"),
             "Foo_Pool = Pool<Foo>|");                                                                                    -- A library's own may hold but a pointer to it.
      check (Image ("std::vector<std::unique_ptr<int> >"),   "");
      check (Image ("std::shared_ptr<std::unique_ptr<int> >"),
             "int_owner = std::unique_ptr<int>|int_owner_shared = std::shared_ptr<std::unique_ptr<int> >|");
   end Copies_Test;



   procedure Iterators_Test
   is
   begin
      check (Image ("std::vector<Bar>::iterator"),
               "Bar_Vector = std::vector<foo::Bar>|"
             & "Bar_Vector_Iterator = __gnu_cxx::__normal_iterator<foo::Bar*, std::vector<foo::Bar> >|");

      check (Image ("std::vector<Bar*>::const_iterator"),
               "Bar_Pointer_Vector = std::vector<foo::Bar*>|"
             & "Bar_Pointer_Vector_const_Iterator = __gnu_cxx::__normal_iterator<foo::Bar* const*, std::vector<foo::Bar*> >|");

      check (Image ("Outer::Table::iterator"),
               "int_Bar_Map = std::map<int, foo::Bar>|"
             & "Table_Iterator = std::_Rb_tree_iterator<std::pair<const int, foo::Bar> >|");

      check (Image ("std::set<int>::iterator"),       "");
      check (Image ("std::vector<int>::reference"),   "");
      check (Image ("Bar::iterator"),                 "");
      check (Image ("::iterator"),                    "");
   end Iterators_Test;



   procedure raw_Types_Test
   --
   -- As SWIG writes them in a message.
   --
   is
   begin
      check (to_CPP ("int"),                                                     "int");
      check (to_CPP ("std::vector<(int,std::allocator<(int)>)>"),                "std::vector<int, std::allocator<int>>");
      check (to_CPP ("std::vector<(p.q(const).foo::Bar)>"),                      "std::vector<const foo::Bar*>");
      check (to_CPP ("std::vector<(q(const).p.foo::Bar)>"),                      "std::vector<foo::Bar* const>");
      check (to_CPP ("std::vector<(int)>::iterator"),                            "std::vector<int>::iterator");
      check (to_CPP ("std::function<(f(int,r.foo::Bar).void)>"),                 "std::function<void (int, foo::Bar&)>");
      check (to_CPP ("std::function<(f().void)>"),                               "std::function<void ()>");

      check (to_CPP ("foo::Pool<(a(10).int)>"),                                  "");
      check (to_CPP ("foo::Pool<(int"),                                          "");
      check (to_CPP (""),                                                        "");

      -- What the standard library gives when there is no argument is left out.
      --
      check (Image (to_CPP ("std::map<(int,foo::Bar,std::less<(int)>,std::allocator<(std::pair<(q(const).int,foo::Bar)>)>)>"), Scope => ""),
             "int_Bar_Map = std::map<int, foo::Bar>|");
   end raw_Types_Test;



   procedure Namespace_Test
   --
   -- That which a macro begins is found in the messages.
   --
   is
      the_Table : Table := to_Table (  "FOO_NAMESPACE_BEGIN"                   & LF
                                     & "template <class T> class Pool {};"     & LF
                                     & "class Bar {};"                         & LF
                                     & "FOO_NAMESPACE_END"                     & LF);


      function Text (the_Type : in String) return String
      is
         Found : constant Vector := to_Instances (the_Type, "", the_Table);
      begin
         return (if Found.is_Empty then "" else to_String (Found.last_Element.Text));
      end Text;

   begin
      check (Text ("Pool<Bar>"),              "");                             -- It is not known how to name them.
      check (Text ("std::vector<int>"),       "std::vector<int>");

      read_Namespace ("Pool<(foo_2::Bar)>",   To => the_Table);                -- SWIG may leave one out.
      check (Text ("Pool<Bar>"),              "foo_2::Pool<foo_2::Bar>");
      check (Text ("foo_2::Pool<Bar>"),       "foo_2::Pool<foo_2::Bar>");
      check (Text ("other::Pool<Bar>"),       "");
   end Namespace_Test;



   procedure Strings_Test
   is
      Choice : constant String := "template <class T> using Choice = typename std::conditional<SAFE, Safe<T>, std::allocator<T>>::type;" & LF;


      function String_of (Text : in String;   Code : in String) return String
      is (standard_String (Text, "", to_Table ("namespace foo {" & LF & Choice & Code & LF & "}")));

   begin
      check (String_of ("foo::Label", "using Label = std::basic_string<char, std::char_traits<char>, Choice<char>>;"),     "foo::Label");
      check (String_of ("foo::Label", "typedef std::basic_string<char, std::char_traits<char>, Choice<char> > Label;"),    "foo::Label");
      check (String_of ("Label",      "typedef std::basic_string<char, std::char_traits<char>, Choice<char> > Label;"),    "foo::Label");

      check (String_of ("foo::Label", "typedef std::basic_string<char, std::char_traits<char>, Safe<char> > Label;"),      "");
      check (String_of ("foo::Label", "typedef std::basic_string<wchar_t, std::char_traits<wchar_t>, Choice<wchar_t> > Label;"), "");
      check (String_of ("foo::Label", "class Label {};"),                                                                  "");
      check (String_of ("foo::Label", ""),                                                                                 "");
   end Strings_Test;



   procedure Names_Test
   is
      the_Table : constant Table := to_Table (the_Types);
   begin
      assert (    has (the_Table, "bar"),       "'Bar' is there, whatever the case ... failed !");
      assert (    has (the_Table, "Inner"),     "A class within another is there ... failed !");
      assert (not has (the_Table, "Missing"),   "'Missing' is not there ... failed !");

      -- The long name tells classes of the same name apart.
      --
      check (to_String (to_Instances ("std::vector<Outer::Inner>", "foo::", the_Table) (1).Name),        "Inner_Vector");
      check (to_String (to_Instances ("std::vector<Outer::Inner>", "foo::", the_Table) (1).long_Name),   "Outer_Inner_Vector");

      assert (    to_Instances ("foo::Bars",             "", the_Table) (1).is_Typedef,   "'Bars' is a typedef ... failed !");
      assert (not to_Instances ("std::vector<foo::Bar>", "", the_Table) (1).is_Typedef,   "'Bar_Vector' is no typedef ... failed !");
   end Names_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Template Tests");

      Framework.add_test_Routine (T, Instances_Test      'Access, "Instances Test");
      Framework.add_test_Routine (T, Typedefs_Test       'Access, "Typedefs Test");
      Framework.add_test_Routine (T, Needs_Test          'Access, "Needs Test");
      Framework.add_test_Routine (T, unfit_Test          'Access, "unfit Test");
      Framework.add_test_Routine (T, several_Headers_Test'Access, "several Headers Test");
      Framework.add_test_Routine (T, Copies_Test         'Access, "Copies Test");
      Framework.add_test_Routine (T, Iterators_Test      'Access, "Iterators Test");
      Framework.add_test_Routine (T, raw_Types_Test      'Access, "raw Types Test");
      Framework.add_test_Routine (T, Namespace_Test      'Access, "Namespace Test");
      Framework.add_test_Routine (T, Strings_Test        'Access, "Strings Test");
      Framework.add_test_Routine (T, Names_Test          'Access, "Names Test");
   end initialize;


end swig4ada_GUI_Tests.Template;
