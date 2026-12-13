with
     swig4ada_GUI.Macro,

     ada.Characters.latin_1,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Macro
is
   use
        Ahven,
        swig4ada_GUI.Macro,
        ada.Strings.unbounded;

   LF : constant String := [1 => ada.Characters.latin_1.LF];
   CR : constant String := [1 => ada.Characters.latin_1.CR];


   procedure check (Actual : in String;   Expected : in String)
   is
   begin
      assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
   end check;



   function Definitions_of (Text : in String) return Definitions
   is
      Result : Definitions;
   begin
      add (Text, To => Result);
      return Result;
   end Definitions_of;



   procedure Renamed_Test
   --
   -- As ICU and gmp rename their functions.
   --
   is
      ICU : constant Definitions := Definitions_of (  "#define U_ICU_VERSION_SUFFIX _78"                                                   & LF
                                                    & "#  define U_DEF_ICU_ENTRY_POINT_RENAME(x,y) x ## y"                                 & LF
                                                    & "#define U_DEF2_ICU_ENTRY_POINT_RENAME(x,y) U_DEF_ICU_ENTRY_POINT_RENAME(x,y)"       & LF
                                                    & "#define U_ICU_ENTRY_POINT_RENAME(x) U_DEF2_ICU_ENTRY_POINT_RENAME(x,U_ICU_VERSION_SUFFIX)" & LF
                                                    & "#define U_ICU_ENTRY_POINT_RENAME(x) x"                                              & LF     -- Of an '#else', which does not count.
                                                    & "#define u_errorName U_ICU_ENTRY_POINT_RENAME(u_errorName)"                          & LF);

      GMP : constant Definitions := Definitions_of (  "#define __MPN(x) __gmpn_##x"     & LF
                                                    & "#define mpn_add __MPN(add)"      & LF
                                                    & "#define mpz_add __gmpz_add"      & CR & LF
                                                    & "#define fann_type float"         & LF
                                                    & "#define XMLPUBFUN"               & LF     -- Which is nothing,
                                                    & "#define LIMIT 10"                & LF     -- no name,
                                                    & "#define png_struct struct png_s" & LF     -- or more than one,
                                                    & "#define self self"               & LF     -- or itself,
                                                    & "#define ping pong"               & LF
                                                    & "#define pong ping"               & LF     -- by another.
                                                    & "#define gone elsewhere"          & LF
                                                    & "#undef  gone"                    & LF
                                                    & "#define back away"               & LF
                                                    & "#undef back"                     & LF
                                                    & "#define back again"              & LF
                                                    & "#define continued \"            & CR & LF
                                                    & "   on_next_line"                 & LF
                                                    & "#define joined a\"              & LF     -- Of two words, which a blank parts,
                                                    & "b"                               & LF
                                                    & "#define pasted p ## q"           & LF     -- which may be joined,
                                                    & "#define CAT(a,b) a ## b"         & LF
                                                    & "#define left_out CAT(,) other"   & LF     -- or left out.
                                                    & "int not_a_macro (void);"         & LF
                                                    & "#ifdef x"                        & LF
                                                    & "#  define indented in_part"      & LF
                                                    & "#endif");
   begin
      check (renamed ("u_errorName", ICU), "u_errorName_78");
      check (renamed ("mpn_add",     GMP), "__gmpn_add");
      check (renamed ("mpz_add",     GMP), "__gmpz_add");
      check (renamed ("fann_type",   GMP), "float");
      check (renamed ("continued",   GMP), "on_next_line");
      check (renamed ("indented",    GMP), "in_part");
      check (renamed ("back",        GMP), "again");          -- After it is undefined, another counts.
      check (renamed ("pasted",      GMP), "pq");
      check (renamed ("left_out",    GMP), "other");
      check (renamed ("joined",      GMP), "");
      check (expanded ("joined",     GMP), "a b");

      check (renamed ("XMLPUBFUN",   GMP), "");
      check (renamed ("LIMIT",       GMP), "");
      check (renamed ("png_struct",  GMP), "");
      check (renamed ("self",        GMP), "");
      check (renamed ("ping",        GMP), "");
      check (renamed ("gone",        GMP), "");
      check (renamed ("__MPN",       GMP), "");                -- Of parameters,
      check (renamed ("not_a_macro", GMP), "");                -- or of no macro.
      check (renamed ("10",          GMP), "");
      check (renamed ("",            GMP), "");

      check (expanded ("ping", GMP), "ping");                  -- Not again within its own expansion.

      declare
         Image : unbounded_String;
      begin
         for Each in Renamings (GMP).Iterate
         loop
            append (Image, Name_Maps.Key (Each) & "=" & Name_Maps.Element (Each) & " ");
         end loop;

         check (to_String (Image), "back=again continued=on_next_line fann_type=float indented=in_part left_out=other mpn_add=__gmpn_add mpz_add=__gmpz_add pasted=pq ");
      end;
   end Renamed_Test;



   procedure Expanded_Test
   --
   -- As the preprocessor expands a macro.
   --
   is
      Defined : constant Definitions := Definitions_of (  "#define STR(x) #x"                    & LF
                                                        & "#define XSTR(x) STR(x)"               & LF
                                                        & "#define V 3"                          & LF
                                                        & "#define CALL(f, ...) f(__VA_ARGS__)"  & LF
                                                        & "#define CAT(a,b) a ## b"              & LF
                                                        & "#define CAT3(a,b,c) a ## b ## c"      & LF
                                                        & "#define F(x) <x>"                     & LF
                                                        & "#define G F"                          & LF
                                                        & "#define OBJ (x)"                      & LF     -- With a blank ahead of its '('.
                                                        & "#define P( a , b ) a+b"               & LF
                                                        & "#define FIRST(a, b) a"                & LF
                                                        & "#define NONE() nothing"               & LF
                                                        & "#define LOOP x LOOP"                  & LF     -- Which is not expanded within its own expansion,
                                                        & "#define LIST(a) a LIST(a)"            & LF
                                                        & "#define PING(a) PONG(a)"              & LF
                                                        & "#define PONG(a) PING(a) a"            & LF
                                                        & "#define ID(x) x"                      & LF
                                                        & "#define WRAP ID(ID)(2)"               & LF     -- Whose ID from the argument is not expanded again.
                                                        & "#define S ""a\""b"" 'c'"              & LF
                                                        & "#define BAD(x"                        & LF     -- Of no end to its parameters,
                                                        & "#define"                              & LF     -- nor a name,
                                                        & "#define 1x y"                         & LF
                                                        & "#  undef"                             & LF
                                                        & "#include <V>"                         & LF
                                                        & "  #  define  SPACED   at  last  ");
   begin
      check (expanded ("XSTR(V)",          Defined), """3""");     -- A parameter is expanded where it is put in,
      check (expanded ("STR(V)",           Defined), """V""");     -- but not where '#' quotes it,
      check (expanded ("CAT(V,V)",         Defined), "VV");        -- nor where '##' joins it.
      check (expanded ("CALL(g, a, (b, c))", Defined), "g ( a , ( b , c ) )");
      check (expanded ("CAT(,x)",          Defined), "x");
      check (expanded ("CAT(x,)",          Defined), "x");
      check (expanded ("CAT3(p,q,r)",      Defined), "pqr");
      check (expanded ("F",                Defined), "F");         -- Not called,
      check (expanded ("G",                Defined), "F");
      check (expanded ("G(1)",             Defined), "< 1 >");     -- but by what follows.
      check (expanded ("F(",               Defined), "F (");
      check (expanded ("OBJ",              Defined), "( x )");
      check (expanded ("P(1,2)",           Defined), "1 + 2");
      check (expanded ("FIRST((1,2),3)",   Defined), "( 1 , 2 )");
      check (expanded ("NONE()",           Defined), "nothing");
      check (expanded ("LOOP",             Defined), "x LOOP");
      check (expanded ("LIST(1)",          Defined), "1 LIST ( 1 )");
      check (expanded ("PING(1)",          Defined), "PING ( 1 ) 1");
      check (expanded ("WRAP",             Defined), "ID ( 2 )");
      check (expanded ("S",                Defined), """a\""b"" 'c'");
      check (expanded ("SPACED",           Defined), "at last");
      check (expanded ("V ## V",           Defined), "3 ## 3");     -- Not of a macro.

      declare
         Image : unbounded_String;
      begin
         for Each of defined_Names (Defined)
         loop
            append (Image, Each & " ");
         end loop;

         check (to_String (Image), "CALL CAT CAT3 F FIRST G ID LIST LOOP NONE OBJ P PING PONG S SPACED STR V WRAP XSTR ");
      end;

      assert (not is_Defined ("BAD", Defined),   "BAD is defined ... failed !");
      assert (not is_Defined ("1x",  Defined),   "1x is defined ... failed !");
      assert (    is_Defined ("V",   Defined),   "V is not defined ... failed !");
   end Expanded_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Macro Tests");

      Framework.add_test_Routine (T, Renamed_Test 'Access, "Renamed Test");
      Framework.add_test_Routine (T, Expanded_Test'Access, "Expanded Test");
   end initialize;


end swig4ada_GUI_Tests.Macro;
